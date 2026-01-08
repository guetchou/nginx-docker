# Nginx Proxy Principal

Proxy Nginx centralisé pour tous les sites avec SSL/TLS automatique via Let's Encrypt.

## 🚀 Démarrage

```bash
docker-compose up -d
./verifier-sites.sh
```

## 📁 Structure

```
nginx-docker/
├── config/conf.d/     # Configurations par site
├── certs/             # Certificats SSL
├── acme/              # Challenges ACME
└── docker-compose.yml
```

## 🔐 Certificats SSL

```bash
# Obtenir tous les certificats
export LETSENCRYPT_EMAIL=gestion.ssl@lvaclean.cg
./obtenir-certificats-sequentiel.sh

# Obtenir un certificat spécifique
./obtenir-certificat.sh example.com www.example.com
```

Le renouvellement est automatique (toutes les 12h).

## 🔧 Scripts disponibles

| Script | Description |
|-------|-------------|
| `verifier-sites.sh` | État des sites et certificats |
| `obtenir-certificats-sequentiel.sh` | Obtient tous les certificats Let's Encrypt |
| `obtenir-certificat.sh` | Obtient un certificat pour un domaine |
| `remettre-sites-en-ligne.sh` | Remet tous les sites en ligne |
| `connecter-conteneurs.sh` | Connecte les conteneurs au réseau |

## 🌐 Sites configurés

- ✅ bantudelice.cg (Let's Encrypt)
- ✅ lvaclean.cg (Let's Encrypt)
- ✅ signal242.cg (Let's Encrypt)
- ✅ prefecturedjouelefini.cg (Let's Encrypt)
- chatwoot.cg, orientationpro.cg, saleor.cg, portainer.cg

## 📝 Commandes utiles

```bash
# Recharger Nginx
docker-compose exec nginx-proxy nginx -s reload

# Logs
docker-compose logs -f nginx-proxy

# Tester la config
docker-compose exec nginx-proxy nginx -t
```

## 🔗 Réseau Docker

Les conteneurs doivent être sur le réseau `nginx-proxy-network` :

```bash
docker network connect nginx-proxy-network mon-container
```
