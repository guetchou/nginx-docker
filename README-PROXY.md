# Nginx Reverse Proxy Principal

Ce Nginx Docker est le proxy principal pour toutes les applications du serveur.

## Structure

- `nginx.conf` - Configuration principale
- `conf.d/` - Tous les fichiers de configuration reverse proxy (un par application)
- `ssl/` - Certificats SSL/TLS
- `logs/` - Logs Nginx
- `html/` - Fichiers statiques

## Ajouter un nouveau reverse proxy

### Méthode 1: Utiliser le script helper

```bash
/opt/nginx-docker/add-reverse-proxy.sh <nom-app> <domaine> <port> [ssl]
```

Exemples:
```bash
# Application HTTP simple
/opt/nginx-docker/add-reverse-proxy.sh lvaclean lvaclean.cg 3000

# Application avec SSL
/opt/nginx-docker/add-reverse-proxy.sh lvaclean lvaclean.cg 3000 ssl
```

### Méthode 2: Créer manuellement un fichier dans conf.d/

1. Créer un fichier `/opt/nginx-docker/conf.d/nom-app.conf`
2. Copier le template depuis `example-app.conf`
3. Modifier selon vos besoins
4. Recharger Nginx: `docker exec nginx-proxy nginx -s reload`

## Commandes utiles

```bash
# Vérifier la configuration
docker exec nginx-proxy nginx -t

# Recharger Nginx (après modification)
docker exec nginx-proxy nginx -s reload

# Redémarrer le conteneur
docker restart nginx-proxy

# Voir les logs
docker logs nginx-proxy
tail -f /opt/nginx-docker/logs/access.log
tail -f /opt/nginx-docker/logs/error.log

# Lister toutes les configurations
ls -la /opt/nginx-docker/conf.d/
```

## Certificats SSL

Pour utiliser HTTPS, placez vos certificats dans:
- `/opt/nginx-docker/ssl/domaine.crt`
- `/opt/nginx-docker/ssl/domaine.key`

Puis modifiez la configuration pour pointer vers ces fichiers.

## Ports

- Port 80 (HTTP) - Exposé
- Port 443 (HTTPS) - Exposé

## Important

- Toutes les applications doivent utiliser ce Nginx comme proxy
- Aucune application ne doit créer son propre Nginx
- Ajoutez simplement un fichier dans `conf.d/` pour chaque nouvelle application
