variable "region" {
  type    = string
  default = "us-west-2"
}

variable "project_name" {
  type    = string
  default = "Github-Actions-and-Terraform-Automation"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "availability_zones" {
  type    = list(string)
  default = ["us-west-2a", "us-west-2b"]
}

variable "allowed_ssh_cidr" {
  type        = string
  description = "Your public IP with /32, for example 203.0.113.10/32"
}

variable "instance_type" {
  type    = string
  default = "t8i.small"
}

variable "ami_id" {
  type    = string
  default = "ami-0c01ecb5085b41ce9"
}