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

variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "db_name" {
  type    = string
  default = "app"
}

variable "db_multi_az" {
  type    = bool
  default = false
}

variable "cors_allowed_origins" {
  type = list(string)
}
