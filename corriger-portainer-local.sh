#!/bin/bash
# Script pour corriger l'environnement "local" dans Portainer sans tout supprimer
# Modifie directement la base de données SQLite

set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔧 CORRECTION DE L'ENVIRONNEMENT LOCAL PORTAINER"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Vérifier si sqlite3 est disponible
if ! command -v sqlite3 &> /dev/null; then
    echo "❌ sqlite3 n'est pas installé. Installation..."
    if command -v yum &> /dev/null; then
        yum install -y sqlite || dnf install -y sqlite
    elif command -v apt-get &> /dev/null; then
        apt-get update && apt-get install -y sqlite3
    else
        echo "❌ Impossible d'installer sqlite3 automatiquement"
        echo "   Installez-le manuellement et relancez le script"
        exit 1
    fi
fi

echo "🛑 Arrêt de Portainer..."
docker stop portainer

echo "💾 Sauvegarde de la base de données..."
DB_PATH="/var/lib/docker/volumes/portainer_data/_data/portainer.db"
BACKUP_PATH="/var/lib/docker/volumes/portainer_data/_data/portainer.db.backup.$(date +%Y%m%d_%H%M%S)"

if [ -f "$DB_PATH" ]; then
    cp "$DB_PATH" "$BACKUP_PATH"
    echo "✅ Sauvegarde créée: $BACKUP_PATH"
else
    echo "❌ Base de données non trouvée: $DB_PATH"
    exit 1
fi

echo ""
echo "🔧 Correction de l'environnement local..."
echo "   Mise à jour de l'endpoint vers: unix:///var/run/docker.sock"

# Utiliser un conteneur temporaire avec sqlite3 pour modifier la base
docker run --rm \
    -v portainer_data:/data \
    -w /data \
    alpine:latest sh -c "
        apk add --no-cache sqlite > /dev/null 2>&1
        sqlite3 portainer.db <<EOF
-- Vérifier les environnements existants
SELECT id, name, url FROM endpoint;

-- Mettre à jour l'environnement local (ID 1 est généralement le local)
UPDATE endpoint 
SET url = 'unix:///var/run/docker.sock',
    public_url = '',
    tls = 0,
    tlsskip_verify = 0
WHERE name = 'local' OR id = 1;

-- Vérifier la mise à jour
SELECT id, name, url FROM endpoint;
EOF
    " || {
    echo "❌ Erreur lors de la modification de la base de données"
    echo "🔄 Restauration de la sauvegarde..."
    cp "$BACKUP_PATH" "$DB_PATH"
    exit 1
}

echo ""
echo "✅ Base de données corrigée!"
echo ""
echo "🔄 Redémarrage de Portainer..."
docker start portainer

echo ""
echo "⏳ Attente du démarrage..."
sleep 5

echo ""
echo "✅ Portainer redémarré!"
echo ""
echo "📋 Vérifiez maintenant dans l'interface Portainer:"
echo "  - L'environnement 'local' devrait être accessible"
echo "  - Settings > Environments > local"
echo ""
echo "💾 Sauvegarde conservée: $BACKUP_PATH"

