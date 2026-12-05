variable "aws_access_key" {
  description = "AWS access key"
  type        = string
  sensitive   = true
}

variable "aws_secret_key" {
  description = "AWS secret key"
  type        = string
  sensitive   = true
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "domain" {
  description = "Primary domain for this environment"
  type        = string
  default     = "v3.dgrebb.com"
}

variable "root_domain" {
  description = "Root domain (for Route53 zone lookup)"
  type        = string
  default     = "dgrebb.com"
}
