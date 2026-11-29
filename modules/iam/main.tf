### Platform Secret ###
# ESO syncs this into cert-manager and external-dns namespaces
resource "aws_secretsmanager_secret" "cloudflare" {
  name                    = "${var.cluster_name}/cloudflare"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "cloudflare" {
  secret_id     = aws_secretsmanager_secret.cloudflare.id
  secret_string = jsonencode({ api_token = var.cloudflare_api_token })
}

### Platform Roles ###
module "aws_lb_controller" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  use_name_prefix                 = false
  name                            = "${var.cluster_name}-aws-lb-controller"
  attach_aws_lb_controller_policy = true

  associations = {
    this = {
      cluster_name    = var.cluster_name
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }
  }
}

module "external_secrets" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  use_name_prefix                       = false
  name                                  = "${var.cluster_name}-external-secrets"
  attach_external_secrets_policy        = true
  external_secrets_secrets_manager_arns = [aws_secretsmanager_secret.cloudflare.arn]
  external_secrets_create_permission    = false

  associations = {
    this = {
      cluster_name    = var.cluster_name
      namespace       = "external-secrets"
      service_account = "external-secrets"
    }
  }
}

### App Roles ###
# One role per ServiceAccount, each gets only what it calls
locals {
  db_secret_statements = var.database_secret_arn == null ? [] : [{
    sid       = "ReadDatabaseSecret"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.database_secret_arn]
  }]
}

module "app_api" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  use_name_prefix      = false
  name                 = "${var.cluster_name}-app-api"
  attach_custom_policy = true

  policy_statements = concat(local.db_secret_statements, [
    {
      sid       = "PresignUploads"
      actions   = ["s3:PutObject", "s3:GetObject"]
      resources = ["${var.uploads_bucket_arn}/uploads/*"]
    },
    {
      sid       = "EnqueueJobs"
      actions   = ["sqs:SendMessage", "sqs:GetQueueAttributes"]
      resources = [var.jobs_queue_arn]
    },
  ])

  associations = {
    this = {
      cluster_name    = var.cluster_name
      namespace       = var.app_namespace
      service_account = "api"
    }
  }
}

module "app_worker" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.11"

  use_name_prefix      = false
  name                 = "${var.cluster_name}-app-worker"
  attach_custom_policy = true

  policy_statements = concat(local.db_secret_statements, [
    {
      sid       = "ReadUploads"
      actions   = ["s3:GetObject"]
      resources = ["${var.uploads_bucket_arn}/uploads/*"]
    },
    {
      sid = "ConsumeJobs"
      actions = [
        "sqs:ReceiveMessage",
        "sqs:DeleteMessage",
        "sqs:ChangeMessageVisibility",
        "sqs:GetQueueAttributes",
      ]
      resources = [var.jobs_queue_arn]
    },
  ])

  associations = {
    this = {
      cluster_name    = var.cluster_name
      namespace       = var.app_namespace
      service_account = "worker"
    }
  }
}
