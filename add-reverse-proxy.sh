#!/bin/bash
# Script pour ajouter un nouveau reverse proxy à Nginx
# Usage: ./add-reverse-proxy.sh <nom-app> <domaine> <port> [ssl]

if [ $# -lt 3 ]; then
    echo "Usage: $0 <nom-app> <domaine> <port> [ssl]"
    echo "Exemple: $0 lvaclean lvaclean.cg 3000 ssl"
    exit 1
fi

APP_NAME=$1
DOMAIN=$2
PORT=$3
SSL=${4:-no}
CONF_FILE="/opt/nginx-docker/conf.d/${APP_NAME}.conf"

if [ -f "$CONF_FILE" ]; then
    echo "Erreur: Le fichier $CONF_FILE existe déjà"
    exit 1
fi

# Créer la configuration HTTP
cat > "$CONF_FILE" << EOF
# Reverse proxy pour $APP_NAME
server {
    listen 80;
    server_name $DOMAIN;
EOF

if [ "$SSL" = "ssl" ]; then
    cat >> "$CONF_FILE" << EOF

    # Redirection HTTPS
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name $DOMAIN;

    ssl_certificate /etc/nginx/ssl/${DOMAIN}.crt;
    ssl_certificate_key /etc/nginx/ssl/${DOMAIN}.key;

    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;
EOF
fi

cat >> "$CONF_FILE" << EOF

    location / {
        proxy_pass http://localhost:$PORT;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
        
        # Timeouts
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
}
EOF

echo "Configuration créée: $CONF_FILE"
echo "Rechargement de Nginx..."
docker exec nginx-proxy nginx -t && docker exec nginx-proxy nginx -s reload

if [ $? -eq 0 ]; then
    echo "✓ Reverse proxy ajouté avec succès pour $DOMAIN -> localhost:$PORT"
    if [ "$SSL" = "ssl" ]; then
        echo "⚠ N'oubliez pas d'ajouter les certificats SSL dans /opt/nginx-docker/ssl/"
    fi
else
    echo "✗ Erreur lors du rechargement de Nginx. Vérifiez la configuration."
    exit 1
fi
