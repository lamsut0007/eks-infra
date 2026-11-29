data "aws_caller_identity" "current" {}

locals {
  cluster_name  = "${var.project_name}-${var.environment}"
  app_namespace = "eks-app"
}

### Networking ###
module "vpc" {
  source = "./modules/vpc"

  name         = local.cluster_name
  cluster_name = local.cluster_name
  vpc_cidr     = "10.40.0.0/16"
}

### Cluster ###
module "eks" {
  source = "./modules/eks"

  cluster_name       = local.cluster_name
  kubernetes_version = var.kubernetes_version
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  cluster_admin_arns = var.cluster_admin_arns
  system_node_group  = var.system_node_group
  enable_karpenter   = var.enable_karpenter

  node_ami_release_version     = var.node_ami_release_version
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs
}

### Registry ###
module "ecr" {
  source = "./modules/ecr"

  repositories = ["eks-app/web", "eks-app/api"]
}

### Data ###
module "data" {
  source = "./modules/data"

  name                   = local.cluster_name
  vpc_id                 = module.vpc.vpc_id
  node_security_group_id = module.eks.node_security_group_id
  db_subnet_group_name   = module.vpc.database_subnet_group_name
  enable_database        = var.enable_database
  database               = var.database
  cors_allowed_origins   = ["https://${var.app_domain_name}", "http://localhost:3000"]
}

### Pod Identity ###
module "iam" {
  source = "./modules/iam"

  cluster_name         = module.eks.cluster_name
  app_namespace        = local.app_namespace
  cloudflare_api_token = var.cloudflare_api_token
  database_secret_arn  = var.enable_database ? module.data.database.secret_arn : null
  uploads_bucket_arn   = module.data.uploads_bucket.arn
  jobs_queue_arn       = module.data.jobs_queue.arn
}

### TLS for ALB ###
module "acm" {
  source = "./modules/acm"
  count  = var.ingress_controller == "alb" ? 1 : 0

  root_domain_name = var.root_domain_name
  domain_name      = var.app_domain_name
}

### GitOps ###
module "argocd" {
  source = "./modules/argocd"

  gitops_repo_url = var.gitops_repo_url
  gitops_revision = var.gitops_revision

  cluster_values = {
    cluster = {
      name      = module.eks.cluster_name
      region    = var.region
      accountId = data.aws_caller_identity.current.account_id
      vpcId     = module.vpc.vpc_id
      vpcCidr   = module.vpc.vpc_cidr
    }
    gitops = {
      repoURL  = var.gitops_repo_url
      revision = var.gitops_revision
    }
    domain = {
      root = var.root_domain_name
      app  = var.app_domain_name
    }
    ingress = {
      controller        = var.ingress_controller
      acmCertificateArn = var.ingress_controller == "alb" ? module.acm[0].certificate_arn : ""
    }
    karpenter = {
      enabled      = var.enable_karpenter
      nodeRoleName = var.enable_karpenter ? module.eks.karpenter.node_role_name : ""
      queueName    = var.enable_karpenter ? module.eks.karpenter.queue_name : ""
    }
    cloudflare = {
      secretName = module.iam.cloudflare_secret_name
    }
    letsencrypt = {
      email = var.letsencrypt_email
    }
    ecr = {
      registry = module.ecr.registry
    }
    app = {
      namespace = local.app_namespace
      database = var.enable_database ? {
        enabled   = true
        host      = module.data.database.host
        port      = module.data.database.port
        name      = module.data.database.name
        secretArn = module.data.database.secret_arn
        } : {
        enabled   = false
        host      = ""
        port      = 5432
        name      = ""
        secretArn = ""
      }
      uploadsBucket = module.data.uploads_bucket.name
      jobsQueueUrl  = module.data.jobs_queue.url
    }
  }

  # Pod Identity must exist before controllers start
  depends_on = [module.eks, module.iam]
}
