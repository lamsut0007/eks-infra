output "cloudflare_secret_name" {
  value = aws_secretsmanager_secret.cloudflare.name
}

output "role_arns" {
  value = {
    aws_lb_controller = module.aws_lb_controller.iam_role_arn
    external_secrets  = module.external_secrets.iam_role_arn
    app_api           = module.app_api.iam_role_arn
    app_worker        = module.app_worker.iam_role_arn
  }
}
