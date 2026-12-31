# Les valeurs affichées après "terraform apply".

output "vpc_id" {
  description = "Identifiant du VPC de Waxtan"
  value       = aws_vpc.principal.id
}

output "subnet_public_id" {
  description = "Identifiant du subnet public"
  value       = aws_subnet.public.id
}

output "security_group_web_id" {
  description = "Identifiant du Security Group web"
  value       = aws_security_group.web.id
}

output "ecr_url" {
  description = "Adresse du dépôt ECR, où la CI enverra l'image"
  value       = aws_ecr_repository.app.repository_url
}

output "ci_role_arn" {
  description = "Rôle que la CI prend avec OIDC"
  value       = aws_iam_role.ci.arn
}

output "serveur_id" {
  description = "Identifiant du serveur EC2"
  value       = aws_instance.serveur.id
}

output "site_url" {
  description = "Adresse provisoire de Waxtan (HTTP, change si le serveur est remplacé)"
  value       = "http://${aws_instance.serveur.public_ip}"
}
