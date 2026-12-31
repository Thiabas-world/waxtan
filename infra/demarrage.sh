#!/bin/bash
# Lancé une seule fois, au premier démarrage du serveur (user data).
# Terraform remplace les valeurs entre accolades avant de l'envoyer.
# Journal sur le serveur : /var/log/cloud-init-output.log
set -euo pipefail
export HOME=/root

dnf install -y docker
systemctl enable --now docker

# Les droits du rôle peuvent mettre quelques secondes à être actifs : on réessaie.
for essai in 1 2 3 4 5 6; do
  if aws ecr get-login-password --region ${region} \
    | docker login --username AWS --password-stdin ${registre} \
    && docker pull ${image}; then
    break
  fi
  echo "Essai $essai : image pas encore accessible, on attend 10 s."
  sleep 10
done

# Le port 80 du serveur mène au port 3000 du conteneur.
# Le conteneur redémarre tout seul après une panne ou un redémarrage.
docker run -d --name waxtan --restart unless-stopped -p 80:3000 ${image}
