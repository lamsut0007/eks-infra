output "cluster" {
  value = {
    name       = module.eks.cluster_name
    endpoint   = module.eks.cluster_endpoint
    region     = var.region
    kubeconfig = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.region}"
  }
}

output "ecr" {
  value = module.ecr.repository_urls
}

output "app" {
  value = {
    url            = "https://${var.app_domain_name}"
    uploads_bucket = module.data.uploads_bucket.name
    jobs_queue_url = module.data.jobs_queue.url
    database_host  = var.enable_database ? module.data.database.host : null
  }
}

output "iam_roles" {
  value = module.iam.role_arns
}
