variable "project_name" {
  type    = string
  default = "eks"
}

variable "environment" {
  type    = string
  default = "production"
}

variable "region" {
  type    = string
  default = "ap-southeast-1"
}

### Cluster ###
variable "kubernetes_version" {
  type    = string
  default = "1.37"
}

variable "cluster_admin_arns" {
  description = "Extra IAM principals with cluster-admin, e.g. your IAM user"
  type        = list(string)
  default     = []
}

variable "system_node_group" {
  type = object({
    instance_types = list(string)
    capacity_type  = string
    min_size       = number
    max_size       = number
    desired_size   = number
  })
  default = {
    instance_types = ["t3.medium", "t3a.medium"]
    capacity_type  = "SPOT"
    min_size       = 2
    max_size       = 4
    desired_size   = 2
  }
}

### Stack Options ###
variable "ingress_controller" {
  description = "traefik (Gateway API behind NLB) or alb (AWS ALB Ingress)"
  type        = string
  default     = "traefik"

  validation {
    condition     = contains(["traefik", "alb"], var.ingress_controller)
    error_message = "ingress_controller must be traefik or alb."
  }
}

variable "enable_karpenter" {
  type    = bool
  default = true
}

variable "enable_database" {
  type    = bool
  default = true
}

### DNS ###
variable "root_domain_name" {
  type    = string
  default = "viutils.com"
}

variable "app_domain_name" {
  type    = string
  default = "eks.viutils.com"
}

variable "cloudflare_api_token" {
  description = "Synced into the cluster for external-dns and cert-manager"
  type        = string
  sensitive   = true
}

variable "letsencrypt_email" {
  type    = string
  default = ""
}

### GitOps ###
variable "gitops_repo_url" {
  type    = string
  default = "https://github.com/lamsut0007/eks-gitops.git"
}

variable "gitops_revision" {
  type    = string
  default = "main"
}
