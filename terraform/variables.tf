variable "aws_region" {
  description = "AWS region for deploying CareerConnect"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project resource prefix"
  type        = string
  default     = "careerconnect"
}

variable "instance_type" {
  description = "EC2 instance size"
  type        = string
  default     = "t3.micro"
}

variable "key_pair_name" {
  description = "Existing AWS EC2 key pair name for SSH access (optional)"
  type        = string
  default     = null
}

variable "ssh_allowed_cidr" {
  description = "CIDR allowed for SSH access"
  type        = string
  default     = "0.0.0.0/0"
}

variable "app_image" {
  description = "Full Docker image URI passed by Jenkins"
  type        = string
  default     = ""
}

variable "django_secret_key" {
  description = "Django SECRET_KEY environment variable"
  type        = string
  sensitive   = true
}

variable "grafana_admin_password" {
  description = "Admin password for Grafana dashboard"
  type        = string
  sensitive   = true
  default     = "admin"
}

variable "monitoring_allowed_cidr" {
  description = "CIDR allowed to access Prometheus UI (port 9090)"
  type        = string
  default     = "0.0.0.0/0"
}
