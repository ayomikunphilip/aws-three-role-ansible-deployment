# This file lists every setting the code can use.
# The real values are filled in inside terraform.tfvars.

variable "aws_region" {
  description = "AWS location where everything is built"
  type        = string
}

variable "project_name" {
  description = "Short name used to label all resources"
  type        = string
}

variable "my_public_ip" {
  description = "Your home or office public IP. Only this IP can use SSH"
  type        = string
}

variable "public_key_path" {
  description = "Path to your SSH public key on your computer"
  type        = string
}

variable "admin_user" {
  description = "Login name for the Ubuntu server"
  type        = string
}

variable "instance_type" {
  description = "Size of the virtual machine (t3.micro is free tier)"
  type        = string
}

variable "db_instance_class" {
  description = "Size of the database machine (db.t3.micro is free tier)"
  type        = string
}

variable "db_name" {
  description = "Name of the database created inside MySQL"
  type        = string
}

variable "db_username" {
  description = "Admin username for the database"
  type        = string
}

variable "db_password" {
  description = "Admin password for the database (set in terraform.tfvars, hidden from Terraform output)"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.db_password) >= 8
    error_message = "The database password must be at least 8 characters long."
  }
}

variable "vpc_cidr" {
  description = "IP range of the private network"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "IP range for the subnet that holds the web server"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidrs" {
  description = "IP ranges for the two private subnets that hold the database"
  type        = list(string)
  default     = ["10.0.2.0/24", "10.0.3.0/24"]
}
