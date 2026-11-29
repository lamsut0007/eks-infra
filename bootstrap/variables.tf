variable "project_name" {
  type    = string
  default = "eks"
}

variable "region" {
  type    = string
  default = "ap-southeast-1"
}

variable "github_owner" {
  type    = string
  default = "lamsut0007"
}

variable "create_github_oidc_provider" {
  description = "False when the account already has token.actions.githubusercontent.com"
  type        = bool
  default     = false
}

variable "ecr_namespace" {
  type    = string
  default = "eks-app"
}

variable "github_roles" {
  type = map(object({
    repo     = string
    subjects = list(string)
  }))
  default = {
    infra = {
      repo     = "eks-infra"
      subjects = ["ref:refs/heads/main", "pull_request", "environment:production"]
    }
    app = {
      repo     = "eks-app"
      subjects = ["ref:refs/heads/main"]
    }
  }
}
