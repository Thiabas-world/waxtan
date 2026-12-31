# EC2 : le serveur qui fait tourner Waxtan.
# Attention : contrairement au réseau, il consomme des crédits tant qu'il tourne.

# Le système de départ : la dernière Amazon Linux 2023, dont AWS publie l'identifiant.
data "aws_ssm_parameter" "amazon_linux" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# --- Le rôle du serveur : ses droits, sans aucune clé posée dessus ----------

# QUI peut prendre le rôle : une machine EC2.
data "aws_iam_policy_document" "serveur_confiance" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "serveur" {
  name               = "${var.projet}-serveur"
  description        = "Role du serveur : lire l'image dans ECR, etre joignable par Session Manager"
  assume_role_policy = data.aws_iam_policy_document.serveur_confiance.json

  tags = {
    Name = "${var.projet}-serveur"
  }
}

# CE QUE le rôle peut faire (1) : télécharger l'image. Lire, jamais écrire.
data "aws_iam_policy_document" "serveur_ecr" {
  statement {
    sid       = "ConnexionEcr"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "LectureImage"
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
    ]
    resources = [aws_ecr_repository.app.arn]
  }
}

resource "aws_iam_role_policy" "serveur_ecr" {
  name   = "lecture-image-ecr"
  role   = aws_iam_role.serveur.id
  policy = data.aws_iam_policy_document.serveur_ecr.json
}

# CE QUE le rôle peut faire (2) : Session Manager, pour entrer sans SSH.
resource "aws_iam_role_policy_attachment" "serveur_ssm" {
  role       = aws_iam_role.serveur.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Le profil d'instance : l'étui qui attache le rôle à une machine EC2.
resource "aws_iam_instance_profile" "serveur" {
  name = "${var.projet}-serveur"
  role = aws_iam_role.serveur.name
}

# --- Le serveur -------------------------------------------------------------

resource "aws_instance" "serveur" {
  ami                         = data.aws_ssm_parameter.amazon_linux.insecure_value
  instance_type               = var.type_instance
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  iam_instance_profile        = aws_iam_instance_profile.serveur.name
  associate_public_ip_address = true

  # Le script lancé une seule fois, au premier démarrage.
  user_data = templatefile("${path.module}/demarrage.sh", {
    region   = var.region
    registre = split("/", aws_ecr_repository.app.repository_url)[0]
    image    = "${aws_ecr_repository.app.repository_url}:${var.image_tag}"
  })
  # Nouvelle image = nouveau serveur ("cattle, not pets").
  user_data_replace_on_change = true

  # Processeur : jamais de supplément facturé en cas de forte charge.
  credit_specification {
    cpu_credits = "standard"
  }

  # Les identifiants du rôle ne s'obtiennent qu'avec un jeton (IMDSv2),
  # et pas depuis l'intérieur du conteneur (un seul saut réseau).
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8 # Go
    encrypted   = true
  }

  # Une nouvelle version d'Amazon Linux ne doit pas remplacer le serveur
  # par surprise au prochain apply.
  lifecycle {
    ignore_changes = [ami]
  }

  # Au démarrage, le serveur a besoin d'Internet et de ses droits.
  depends_on = [
    aws_route_table_association.public,
    aws_vpc_security_group_egress_rule.tout,
    aws_iam_role_policy.serveur_ecr,
    aws_iam_role_policy_attachment.serveur_ssm,
  ]

  tags = {
    Name = "${var.projet}-serveur"
  }
}
