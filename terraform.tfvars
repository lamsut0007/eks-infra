project_name = "eks"
environment  = "production"
region       = "ap-southeast-1"

kubernetes_version = "1.37"

# traefik | alb
ingress_controller = "traefik"
enable_karpenter   = true
enable_database    = true

root_domain_name = "viutils.com"
app_domain_name  = "eks.viutils.com"
