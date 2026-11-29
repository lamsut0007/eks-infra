variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "node_security_group_id" {
  type = string
}

variable "db_subnet_group_name" {
  type = string
}

variable "enable_database" {
  type    = bool
  default = true
}

variable "db_engine_version" {
  type    = string
  default = "18"
}

variable "database" {
  type = object({
    instance_class      = string
    multi_az            = bool
    deletion_protection = bool
    skip_final_snapshot = bool
    backup_retention    = number
  })
}

variable "db_name" {
  type    = string
  default = "app"
}


variable "cors_allowed_origins" {
  type = list(string)
}
