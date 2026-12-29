# OIDC : la CI (GitHub Actions) entre dans AWS sans aucune clé enregistrée.
#   1. GitHub remet au job un jeton signé : "je suis la branche main de waxtan".
#   2. AWS vérifie la signature, puis les conditions du rôle ci-dessous.
#   3. AWS prête le rôle : des identifiants temporaires, qui expirent seuls.

# Le compte AWS fait confiance aux jetons signés par GitHub Actions.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"] # à qui le jeton est destiné : AWS

  tags = {
    Name = "${var.projet}-github-oidc"
  }
}

# QUI peut prendre le rôle : uniquement la branche main de CE dépôt.
data "aws_iam_policy_document" "ci_confiance" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # StringEquals, sans joker : une pull request ou un autre dépôt est refusé.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${var.github_depot_sub}:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "ci" {
  name               = "${var.projet}-ci"
  description        = "Role de la CI GitHub Actions : envoyer l'image dans ECR"
  assume_role_policy = data.aws_iam_policy_document.ci_confiance.json

  tags = {
    Name = "${var.projet}-ci"
  }
}

# CE QUE le rôle peut faire : envoyer une image dans le dépôt waxtan, rien d'autre.
data "aws_iam_policy_document" "ci_ecr" {
  # Demander le jeton de connexion à ECR. AWS n'accepte que "*" pour cette action.
  statement {
    sid       = "ConnexionEcr"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EnvoiImage"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
    ]
    resources = [aws_ecr_repository.app.arn]
  }
}

resource "aws_iam_role_policy" "ci_ecr" {
  name   = "envoi-image-ecr"
  role   = aws_iam_role.ci.id
  policy = data.aws_iam_policy_document.ci_ecr.json
}
