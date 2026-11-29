output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  value = module.eks.cluster_certificate_authority_data
}

output "node_security_group_id" {
  value = module.eks.node_security_group_id
}

output "karpenter" {
  value = var.enable_karpenter ? {
    node_role_name = module.karpenter[0].node_iam_role_name
    queue_name     = module.karpenter[0].queue_name
  } : null
}
