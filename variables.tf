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

variable "node_ami_release_version" {
  description = "EKS optimized AL2023 release for the system node group, e.g. 1.37.1-20261119"
  type        = string
  default     = "1.37.1-20261119"
}

variable "endpoint_public_access_cidrs" {
  description = "Who can reach the EKS API. CI runners have no fixed IP, so the default is open and IAM does the gating"
  type        = list(string)
  default     = ["0.0.0.0/0"]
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
    instance_types = ["t3.medium"]
    capacity_type  = "ON_DEMAND"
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

variable "database" {
  description = "Defaults favour teardown, flip protection and snapshots on for long-lived data"
  type = object({
    instance_class      = optional(string, "db.t4g.micro")
    multi_az            = optional(bool, false)
    deletion_protection = optional(bool, false)
    skip_final_snapshot = optional(bool, true)
    backup_retention    = optional(number, 7)
  })
  default = {}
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
