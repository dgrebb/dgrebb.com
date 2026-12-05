variable "domain" {
  description = "Primary domain"
  type        = string
}

variable "root_domain" {
  description = "Root domain for the Route53 zone"
  type        = string
}

variable "record_domains" {
  description = "List of domains to create records for"
  type        = list(string)
}

variable "cloudfront_domain_name" {
  description = "CloudFront distribution domain name"
  type        = string
}

variable "cloudfront_hosted_zone_id" {
  description = "CloudFront hosted zone ID"
  type        = string
}

variable "create_certificate" {
  description = "Create a new ACM certificate"
  type        = bool
  default     = true
}

variable "certificate_sans" {
  description = "Subject alternative names for the certificate"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
