#!/bin/bash
# Script pour remettre tous les sites en ligne un par un en HTTPS

set +e  # Ne pas s'arrêter à la première erreur

NETWORK="nginx-proxy-network"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔄 Remise en ligne des sites en HTTPS"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Définir les sites et leurs conteneurs upstream
declare -A SITES=(
    ["bantudelice"]="bantudelice_backend"
    ["chatwoot"]="chatwoot-rails-1"
    ["easypanel"]="easypanel.1.fg2ibosnaimo3y3nry5caz5te"
    ["lvaclean"]="lvaclean-frontend"
    ["orientationpro"]="orientationpro-web-1"
    ["portainer"]="portainer"
    ["prefecture"]="prefecture_directus"
    ["saleor"]="saleor-platform-storefront-1 saleor-platform-api-1 saleor-platform-dashboard-1"
    ["signalcity"]=""
    ["traefik"]="traefik.1.hoaahxkv1t82lt56oz5jn9la4"
)

SUCCESS=0
FAILED=0
SKIPPED=0

# Fonction pour connecter un conteneur au réseau
connect_container() {
    local container=$1
    local site=$2
    
    # Ignorer les IDs Docker Swarm trop longs (seront gérés différemment)
    if [ ${#container} -gt 30 ]; then
        echo "  ⚠ $container: ID Docker Swarm, vérification manuelle nécessaire"
        return 1
    fi
    
    # Vérifier si le conteneur existe
    if ! docker ps -a --format "{{.Names}}" | grep -q "^${container}$"; then
        echo "  ✗ $container: Conteneur non trouvé"
        return 1
    fi
    
    # Vérifier si déjà connecté
    if docker inspect "$container" --format '{{range $net, $conf := .NetworkSettings.Networks}}{{$net}} {{end}}' 2>/dev/null | grep -q "$NETWORK"; then
        echo "  ✓ $container: Déjà connecté"
        return 0
    fi
    
    # Connecter au réseau
    if docker network connect "$NETWORK" "$container" 2>/dev/null; then
        echo "  ✓ $container: Connecté"
        return 0
    else
        echo "  ✗ $container: Erreur de connexion"
        return 1
    fi
}

# Fonction pour vérifier les certificats SSL
check_cert() {
    local domain=$1
    
    if [ -f "certs/live/$domain/fullchain.pem" ]; then
        EXPIRY=$(openssl x509 -enddate -noout -in "certs/live/$domain/fullchain.pem" 2>/dev/null | cut -d= -f2)
        EXPIRY_EPOCH=$(date -d "$EXPIRY" +%s 2>/dev/null || echo "0")
        NOW_EPOCH=$(date +%s)
        DAYS_LEFT=$(( ($EXPIRY_EPOCH - $NOW_EPOCH) / 86400 ))
        
        if [ $DAYS_LEFT -gt 0 ]; then
            echo "  ✅ Certificat valide ($DAYS_LEFT jours restants)"
            return 0
        else
            echo "  ⚠️  Certificat expiré"
            return 1
        fi
    elif [ -f "certs/$domain/fullchain.pem" ]; then
        echo "  ⚠️  Certificat temporaire présent"
        return 0
    else
        echo "  ❌ Certificat manquant"
        return 1
    fi
}

# Fonction pour tester un site
test_site() {
    local domain=$1
    
    echo "  🔍 Test de connectivité..."
    
    # Test HTTP (doit rediriger vers HTTPS)
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -k http://localhost/ -H "Host: $domain" 2>/dev/null || echo "000")
    if [ "$HTTP_CODE" = "301" ] || [ "$HTTP_CODE" = "302" ]; then
        echo "  ✓ HTTP redirection OK"
    else
        echo "  ⚠️  HTTP: Code $HTTP_CODE"
    fi
    
    # Test HTTPS
    HTTPS_CODE=$(curl -s -o /dev/null -w "%{http_code}" -k https://localhost/ -H "Host: $domain" 2>/dev/null || echo "000")
    if [ "$HTTPS_CODE" = "200" ] || [ "$HTTPS_CODE" = "301" ] || [ "$HTTPS_CODE" = "302" ]; then
        echo "  ✅ HTTPS: Code $HTTPS_CODE"
        return 0
    else
        echo "  ❌ HTTPS: Code $HTTPS_CODE"
        return 1
    fi
}

# Traiter chaque site
for site in "${!SITES[@]}"; do
    containers="${SITES[$site]}"
    
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📋 Site: $site"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    
    # Vérifier si le fichier de configuration existe
    if [ ! -f "config/conf.d/${site}.conf" ]; then
        echo "  ⏭️  Fichier de configuration manquant, ignoré"
        SKIPPED=$((SKIPPED + 1))
        continue
    fi
    
    # Extraire le domaine principal depuis la config
    DOMAIN=$(grep -h "server_name" "config/conf.d/${site}.conf" | head -1 | grep -oE "[a-zA-Z0-9.-]+\.[a-z]+" | head -1)
    
    if [ -z "$DOMAIN" ]; then
        echo "  ⚠️  Domaine non trouvé dans la config"
        FAILED=$((FAILED + 1))
        continue
    fi
    
    echo "  🌐 Domaine: $DOMAIN"
    
    # Vérifier les certificats
    check_cert "$DOMAIN"
    CERT_OK=$?
    
    # Connecter les conteneurs
    echo "  🔌 Connexion des conteneurs..."
    CONNECTED=0
    for container in $containers; do
        if connect_container "$container" "$site"; then
            CONNECTED=$((CONNECTED + 1))
        fi
    done
    
    if [ $CONNECTED -eq 0 ] && [ ${#containers} -gt 0 ]; then
        echo "  ⚠️  Aucun conteneur connecté"
    fi
    
    # Recharger Nginx si des conteneurs ont été connectés
    if [ $CONNECTED -gt 0 ]; then
        echo "  🔄 Rechargement de Nginx..."
        docker-compose exec -T nginx-proxy nginx -s reload 2>/dev/null || true
        sleep 2
    fi
    
    # Tester le site
    test_site "$DOMAIN"
    TEST_OK=$?
    
    if [ $TEST_OK -eq 0 ]; then
        echo "  ✅ Site $site opérationnel"
        SUCCESS=$((SUCCESS + 1))
    else
        echo "  ❌ Site $site en erreur"
        FAILED=$((FAILED + 1))
    fi
    
    echo ""
    sleep 1
done

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Résumé:"
echo "   ✅ Succès: $SUCCESS"
echo "   ❌ Échecs: $FAILED"
echo "   ⏭️  Ignorés: $SKIPPED"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

