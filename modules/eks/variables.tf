variable "cluster_name" {
  type = string
}

variable "kubernetes_version" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "node_ami_release_version" {
  type = string
}

variable "endpoint_public_access_cidrs" {
  type = list(string)
}

variable "cluster_admin_arns" {
  type    = list(string)
  default = []
}

variable "system_node_group" {
  type = object({
    instance_types = list(string)
    capacity_type  = string
    min_size       = number
    max_size       = number
    desired_size   = number
  })
}

variable "enable_karpenter" {
  type    = bool
  default = true
}
