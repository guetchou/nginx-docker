#!/bin/bash
# Script pour connecter automatiquement tous les conteneurs nécessaires au réseau nginx-proxy

set -e

NETWORK="nginx-proxy-network"

echo "Connexion des conteneurs au réseau $NETWORK..."
echo ""

# Extraire tous les noms de conteneurs upstream depuis les configs
UPSTREAMS=$(grep -h "server " config/conf.d/*.conf | grep -oE "[a-zA-Z0-9_-]+:[0-9]+" | cut -d: -f1 | sort -u)

CONNECTED=0
SKIPPED=0
NOT_FOUND=0

for container in $UPSTREAMS; do
    # Ignorer les IDs Docker Swarm (trop longs)
    if [ ${#container} -gt 20 ]; then
        echo "  ⚠ $container: ID Docker Swarm, ignoré"
        SKIPPED=$((SKIPPED + 1))
        continue
    fi
    
    # Vérifier si le conteneur existe
    if ! docker ps -a --format "{{.Names}}" | grep -q "^${container}$"; then
        echo "  ✗ $container: Conteneur non trouvé"
        NOT_FOUND=$((NOT_FOUND + 1))
        continue
    fi
    
    # Vérifier si déjà connecté
    if docker inspect "$container" --format '{{range $net, $conf := .NetworkSettings.Networks}}{{$net}} {{end}}' 2>/dev/null | grep -q "$NETWORK"; then
        echo "  ✓ $container: Déjà connecté"
        SKIPPED=$((SKIPPED + 1))
    else
        # Connecter au réseau
        if docker network connect "$NETWORK" "$container" 2>/dev/null; then
            echo "  ✓ $container: Connecté"
            CONNECTED=$((CONNECTED + 1))
        else
            echo "  ✗ $container: Erreur de connexion"
            NOT_FOUND=$((NOT_FOUND + 1))
        fi
    fi
done

echo ""
echo "Résumé:"
echo "  - Connectés: $CONNECTED"
echo "  - Déjà connectés: $SKIPPED"
echo "  - Non trouvés/erreurs: $NOT_FOUND"
echo ""
echo "Redémarrez nginx-proxy si des conteneurs ont été connectés:"
echo "  docker-compose restart nginx-proxy"

