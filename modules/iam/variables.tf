variable "cluster_name" {
  type = string
}

variable "app_namespace" {
  type = string
}

variable "cloudflare_api_token" {
  type      = string
  sensitive = true
}

variable "database_secret_arn" {
  type    = string
  default = null
}

variable "uploads_bucket_arn" {
  type = string
}

variable "jobs_queue_arn" {
  type = string
}
