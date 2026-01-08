#!/bin/bash
# Script de vérification de l'état des sites configurés

set -e

echo "=== Vérification des sites nginx ==="
echo ""

# Vérifier l'état de nginx
echo "1. État des services Docker:"
docker-compose ps --format "  {{.Name}}: {{.Status}}"
echo ""

# Vérifier la configuration nginx
echo "2. Test de la configuration nginx:"
if docker-compose exec -T nginx-proxy nginx -t 2>&1 | grep -q "successful"; then
    echo "  ✓ Configuration nginx valide"
else
    echo "  ✗ Erreur dans la configuration nginx"
    docker-compose exec -T nginx-proxy nginx -t 2>&1 | grep -E "error|emerg"
fi
echo ""

# Lister les domaines configurés
echo "3. Domaines configurés:"
DOMAINES=$(grep -h "server_name" config/conf.d/*.conf | grep -oE "[a-zA-Z0-9.-]+\.[a-z]+" | sort -u)
echo "$DOMAINES" | while read domaine; do
    echo "  - $domaine"
done
echo ""

# Vérifier les conteneurs upstream
echo "4. Conteneurs upstream (applications):"
UPSTREAMS=$(grep -h "server " config/conf.d/*.conf | grep -oE "[a-zA-Z0-9_-]+:[0-9]+" | cut -d: -f1 | sort -u)
for upstream in $UPSTREAMS; do
    if docker ps --format "{{.Names}}" | grep -q "^${upstream}$"; then
        STATUS=$(docker ps --filter "name=^${upstream}$" --format "{{.Status}}")
        NETWORK=$(docker inspect "$upstream" --format '{{range $net, $conf := .NetworkSettings.Networks}}{{$net}} {{end}}' 2>/dev/null | grep -q nginx-proxy-network && echo "✓" || echo "✗")
        echo "  $NETWORK $upstream: $STATUS"
    else
        echo "  ✗ $upstream: Conteneur non trouvé"
    fi
done
echo ""

# Vérifier les certificats
echo "5. État des certificats SSL:"
for cert_dir in certs/*/; do
    if [ -d "$cert_dir" ]; then
        domain=$(basename "$cert_dir")
        if [ -f "$cert_dir/fullchain.pem" ] && [ -f "$cert_dir/privkey.pem" ]; then
            if [ -L "$cert_dir/fullchain.pem" ]; then
                echo "  ✓ $domain: Certificat Let's Encrypt (lien symbolique)"
            else
                echo "  ⚠ $domain: Certificat auto-signé temporaire"
            fi
        else
            echo "  ✗ $domain: Certificat manquant"
        fi
    fi
done
echo ""

# Test de connectivité HTTP
echo "6. Test de connectivité:"
if curl -s -o /dev/null -w "  HTTP: %{http_code}\n" http://localhost > /dev/null 2>&1; then
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost)
    echo "  ✓ HTTP (port 80): $HTTP_CODE"
else
    echo "  ✗ HTTP (port 80): Non accessible"
fi

if curl -s -k -o /dev/null -w "  HTTPS: %{http_code}\n" https://localhost > /dev/null 2>&1; then
    HTTPS_CODE=$(curl -s -k -o /dev/null -w "%{http_code}" https://localhost)
    echo "  ✓ HTTPS (port 443): $HTTPS_CODE"
else
    echo "  ✗ HTTPS (port 443): Non accessible"
fi
echo ""

echo "=== Vérification terminée ==="

