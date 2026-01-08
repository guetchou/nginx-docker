#!/bin/bash
# Script séquentiel pour obtenir les certificats Let's Encrypt un par un

set -e

EMAIL="${LETSENCRYPT_EMAIL:-gestion.ssl@lvaclean.cg}"

echo "=== Obtention des certificats Let's Encrypt (séquentiel) ==="
echo "Email: $EMAIL"
echo ""

# Extraire tous les domaines uniques
DOMAINES=$(grep -h "server_name" config/conf.d/*.conf | grep -oE "[a-zA-Z0-9.-]+\.[a-z]+" | sort -u)

# Grouper par domaine principal
declare -A DOMAINES_GROUPES

for domaine in $DOMAINES; do
    if [[ $domaine == www.* ]]; then
        continue
    fi
    
    DOMAIN_PRINCIPAL=$(echo $domaine | awk -F. '{print $(NF-1)"."$NF}')
    
    if [ -z "${DOMAINES_GROUPES[$DOMAIN_PRINCIPAL]}" ]; then
        DOMAINES_GROUPES[$DOMAIN_PRINCIPAL]="$domaine"
    else
        DOMAINES_GROUPES[$DOMAIN_PRINCIPAL]="${DOMAINES_GROUPES[$DOMAIN_PRINCIPAL]} $domaine"
    fi
done

SUCCESS=0
FAILED=0
SKIPPED=0

# Traiter chaque domaine un par un
for domain_principal in "${!DOMAINES_GROUPES[@]}"; do
    DOMAINES_GROUPE="${DOMAINES_GROUPES[$domain_principal]}"
    
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📋 Domaine: $domain_principal"
    echo "   Domaines: $DOMAINES_GROUPE"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    
    # Vérifier si certificat existe déjà et valide
    if [ -f "certs/live/$domain_principal/fullchain.pem" ]; then
        EXPIRY=$(openssl x509 -enddate -noout -in "certs/live/$domain_principal/fullchain.pem" 2>/dev/null | cut -d= -f2)
        EXPIRY_EPOCH=$(date -d "$EXPIRY" +%s 2>/dev/null || echo "0")
        NOW_EPOCH=$(date +%s)
        DAYS_LEFT=$(( ($EXPIRY_EPOCH - $NOW_EPOCH) / 86400 ))
        
        if [ $DAYS_LEFT -gt 30 ]; then
            echo "⏭️  Ignoré (valide encore $DAYS_LEFT jours)"
            SKIPPED=$((SKIPPED + 1))
            continue
        fi
    fi
    
    # Obtenir le certificat
    echo "🔄 Obtention du certificat..."
    
    if docker run --rm \
        -v "$(pwd)/certs:/etc/letsencrypt" \
        -v "$(pwd)/acme:/var/www/certbot" \
        -v "$(pwd)/logs:/var/log/letsencrypt" \
        --network nginx-proxy-network \
        certbot/certbot:latest \
        certonly \
        --webroot \
        -w /var/www/certbot \
        --email "$EMAIL" \
        --agree-tos \
        --no-eff-email \
        --non-interactive \
        -d $(echo $DOMAINES_GROUPE | tr ' ' ',') \
        2>&1 | tee "/tmp/certbot-${domain_principal}.log"; then
        
        # Créer les liens symboliques
        mkdir -p "certs/$domain_principal"
        if [ -f "certs/live/$domain_principal/fullchain.pem" ]; then
            ln -sf "../live/$domain_principal/fullchain.pem" "certs/$domain_principal/fullchain.pem" 2>/dev/null || true
            ln -sf "../live/$domain_principal/privkey.pem" "certs/$domain_principal/privkey.pem" 2>/dev/null || true
            echo "  ✅ Liens symboliques créés"
        else
            echo "  ⚠️  Certificat obtenu mais fichiers non trouvés dans certs/live/"
        fi
        
        echo "✅ Succès pour $domain_principal"
        SUCCESS=$((SUCCESS + 1))
        
        # Recharger Nginx pour ce domaine
        echo "🔄 Rechargement de Nginx..."
        docker-compose exec -T nginx-proxy nginx -s reload || true
    else
        echo "❌ Échec pour $domain_principal"
        echo "   Voir les logs: /tmp/certbot-${domain_principal}.log"
        FAILED=$((FAILED + 1))
    fi
    
    # Pause entre les requêtes pour éviter les limites de taux
    if [ $SUCCESS -gt 0 ] || [ $FAILED -gt 0 ]; then
        echo "⏳ Pause de 5 secondes..."
        sleep 5
    fi
done

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Résumé:"
echo "   ✅ Succès: $SUCCESS"
echo "   ❌ Échecs: $FAILED"
echo "   ⏭️  Ignorés: $SKIPPED"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ $SUCCESS -gt 0 ]; then
    echo ""
    echo "🔄 Rechargement final de Nginx..."
    docker-compose exec -T nginx-proxy nginx -s reload || true
fi

