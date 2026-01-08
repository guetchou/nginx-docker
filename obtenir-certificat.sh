#!/bin/bash
# Script pour obtenir un certificat Let's Encrypt pour un domaine

set -e

if [ $# -lt 1 ]; then
    echo "Usage: $0 <domaine> [domaine2 ...]"
    echo "Exemple: $0 example.com www.example.com"
    exit 1
fi

DOMAINES="$@"
EMAIL="${LETSENCRYPT_EMAIL:-admin@example.com}"

echo "Obtention du certificat Let's Encrypt pour: $DOMAINES"
echo "Email: $EMAIL"

# Créer le répertoire acme si nécessaire
mkdir -p acme

# Obtenir le certificat
docker-compose run --rm certbot certonly \
    --webroot \
    -w /var/www/certbot \
    --email "$EMAIL" \
    --agree-tos \
    --no-eff-email \
    -d $(echo $DOMAINES | tr ' ' ',')

# Créer les liens symboliques pour nginx
# Let's Encrypt stocke les certificats dans live/<domaine>/
# On crée des liens dans certs/<domaine>/ pour correspondre aux configs nginx
for domaine in $DOMAINES; do
    # Extraire le domaine principal (sans www, prendre le premier)
    DOMAIN_PRINCIPAL=$(echo $DOMAINES | awk '{print $1}' | sed 's/^www\.//')
    
    # Créer le répertoire pour le domaine
    mkdir -p "certs/$DOMAIN_PRINCIPAL"
    
    # Créer les liens symboliques vers les certificats Let's Encrypt
    # Les certificats sont dans ./certs/live/<domaine>/ (monté depuis /etc/letsencrypt)
    if [ ! -L "certs/$DOMAIN_PRINCIPAL/fullchain.pem" ]; then
        ln -sf "../live/$DOMAIN_PRINCIPAL/fullchain.pem" "certs/$DOMAIN_PRINCIPAL/fullchain.pem"
    fi
    if [ ! -L "certs/$DOMAIN_PRINCIPAL/privkey.pem" ]; then
        ln -sf "../live/$DOMAIN_PRINCIPAL/privkey.pem" "certs/$DOMAIN_PRINCIPAL/privkey.pem"
    fi
    
    echo "Liens symboliques créés pour $DOMAIN_PRINCIPAL"
    break  # On ne traite que le premier domaine
done

echo "Certificat obtenu avec succès!"
echo "Redémarrez nginx avec: docker-compose restart nginx-proxy"

