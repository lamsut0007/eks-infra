variable "argocd_chart_version" {
  type    = string
  default = "10.20.0"
}

variable "argocd_apps_chart_version" {
  type    = string
  default = "2.0.10"
}

variable "gitops_repo_url" {
  type = string
}

variable "gitops_revision" {
  type = string
}

variable "cluster_values" {
  description = "Values passed to the root chart in the GitOps repo"
  type        = any
}
