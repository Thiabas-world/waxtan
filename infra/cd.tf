# CD : la CI demande au serveur d'installer la nouvelle image.
# Elle passe par AWS Systems Manager (SSM) : pas de SSH, pas de port ouvert.

# La seule commande que la CI peut lancer sur le serveur. Son contenu est figé
# ici : la CI choisit l'image, pas ce qui s'exécute.
resource "aws_ssm_document" "deployer" {
  name            = "${var.projet}-deployer"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Installe une image de Waxtan, avec retour en arriere si elle ne repond pas"
    parameters = {
      ImageTag = {
        type           = "String"
        description    = "Hash complet du commit a deployer"
        allowedPattern = "^[0-9a-f]{40}$"
      }
    }
    mainSteps = [{
      action = "aws:runShellScript"
      name   = "deployer"
      inputs = {
        timeoutSeconds = "300"
        # replace : retire les fins de ligne Windows, que bash refuse.
        runCommand = split("\n", replace(templatefile("${path.module}/deploiement.sh", {
          region   = var.region
          registre = split("/", aws_ecr_repository.app.repository_url)[0]
          depot    = aws_ecr_repository.app.repository_url
        }), "\r", ""))
      }
    }]
  })

  tags = {
    Name = "${var.projet}-deployer"
  }
}

# Les droits ajoutés au rôle de la CI (sa politique de confiance ne change pas).
data "aws_iam_policy_document" "ci_deploiement" {
  # Lancer CETTE commande sur CE serveur, rien d'autre.
  statement {
    sid     = "LancerDeploiement"
    actions = ["ssm:SendCommand"]
    resources = [
      aws_ssm_document.deployer.arn,
      aws_instance.serveur.arn,
    ]
  }

  # Trouver le serveur et lire le résultat. Lecture seule : AWS n'accepte
  # que "*" pour ces deux actions.
  statement {
    sid = "SuivreDeploiement"
    actions = [
      "ec2:DescribeInstances",
      "ssm:GetCommandInvocation",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "ci_deploiement" {
  name   = "deploiement-serveur"
  role   = aws_iam_role.ci.id
  policy = data.aws_iam_policy_document.ci_deploiement.json
}
