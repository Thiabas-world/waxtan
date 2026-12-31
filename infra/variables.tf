# Les paramètres réglables de l'infrastructure.

variable "region" {
  description = "Région AWS où tout est créé"
  type        = string
  default     = "eu-north-1" # Stockholm : la région du projet Waxtan-Project
}

variable "projet" {
  description = "Nom du projet, utilisé dans les noms et les étiquettes"
  type        = string
  default     = "waxtan"
}

variable "environnement" {
  description = "Environnement déployé (prod, staging...)"
  type        = string
  default     = "prod"
}

variable "github_depot_sub" {
  description = "Début du champ sub des jetons OIDC de GitHub pour ce dépôt"
  type        = string
  # Les numéros sont les identifiants permanents du propriétaire et du dépôt.
  # Obtenu avec : gh api repos/Thiabas-world/waxtan/actions/oidc/customization/sub
  default = "repo:Thiabas-world@259090175/waxtan@1402372324"
}

variable "type_instance" {
  description = "Taille du serveur EC2"
  type        = string
  default     = "t3.micro" # 2 vCPU, 1 Go de mémoire
}

variable "image_tag" {
  description = "Image à faire tourner : le hash du commit, visible dans ECR"
  type        = string
  default     = "9c796477d7e8b27d2d02cbacd6f58f2372abd43c"
}
