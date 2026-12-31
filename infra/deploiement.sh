#!/bin/bash
# Lancé sur le serveur à chaque déploiement (par la CI, via Session Manager).
# Terraform remplace les valeurs entre accolades simples. SSM remplace
# ImageTag, après avoir vérifié que c'est bien un hash de commit.
set -euo pipefail
export HOME=/root

IMAGE="${depot}:{{ ImageTag }}"

aws ecr get-login-password --region ${region} \
  | docker login --username AWS --password-stdin ${registre}
# Télécharger AVANT d'arrêter l'ancienne version : la coupure dure moins longtemps.
docker pull --quiet "$IMAGE"

# Le site répond-il ? On essaie pendant 30 secondes environ.
site_repond() {
  for essai in $(seq 1 15); do
    if curl -fsS -m 2 -o /dev/null http://localhost; then return 0; fi
    sleep 2
  done
  return 1
}

# L'ancienne version est mise de côté, pas supprimée.
if docker container inspect waxtan >/dev/null 2>&1; then
  docker rm -f waxtan-avant >/dev/null 2>&1 || true
  docker stop waxtan
  docker rename waxtan waxtan-avant
fi

if docker run -d --name waxtan --restart unless-stopped -p 80:3000 "$IMAGE" && site_repond; then
  docker rm -f waxtan-avant >/dev/null 2>&1 || true
  docker image prune -af >/dev/null # libère le disque (8 Go)
  echo "Déploiement réussi : {{ ImageTag }}"
else
  echo "La nouvelle version ne répond pas : retour à l'ancienne." >&2
  docker logs --tail 20 waxtan >&2 || true
  docker rm -f waxtan >/dev/null 2>&1 || true
  if docker container inspect waxtan-avant >/dev/null 2>&1; then
    docker rename waxtan-avant waxtan
    docker start waxtan
  fi
  exit 1
fi
