#!/bin/bash
# Script pour réinitialiser l'environnement "local" dans Portainer
# Ce script supprime la base de données Portainer et force la recréation de l'environnement local

set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "⚠️  RÉINITIALISATION DE L'ENVIRONNEMENT LOCAL PORTAINER"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "⚠️  ATTENTION: Cette opération va supprimer toutes les configurations Portainer!"
echo "   - Tous les environnements configurés"
echo "   - Tous les utilisateurs (sauf admin)"
echo "   - Toutes les configurations"
echo ""
read -p "Voulez-vous continuer? (tapez 'OUI' pour confirmer): " confirmation

if [ "$confirmation" != "OUI" ]; then
    echo "❌ Opération annulée"
    exit 1
fi

echo ""
echo "🛑 Arrêt de Portainer..."
docker stop portainer || true

echo "🗑️  Suppression de la base de données Portainer..."
docker volume rm portainer_data 2>/dev/null || {
    echo "⚠️  Le volume existe encore, tentative de suppression des fichiers..."
    docker run --rm -v portainer_data:/data alpine sh -c "rm -rf /data/*" 2>/dev/null || true
}

echo "🔄 Redémarrage de Portainer..."
docker start portainer || docker run -d \
    --name portainer \
    --restart unless-stopped \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v portainer_data:/data \
    portainer/portainer-ce:latest

echo ""
echo "⏳ Attente du démarrage de Portainer..."
sleep 5

echo ""
echo "✅ Portainer réinitialisé!"
echo ""
echo "📋 Prochaines étapes:"
echo "  1. Accédez à l'interface Portainer"
echo "  2. Créez un compte administrateur (première connexion)"
echo "  3. L'environnement 'local' sera automatiquement créé avec le socket Docker"
echo ""
echo "🌐 Portainer devrait maintenant fonctionner correctement"

