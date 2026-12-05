variable "domain" {
  description = "Primary domain for the site"
  type        = string
}

variable "bucket_name" {
  description = "S3 bucket name (usually domain with dots replaced by dashes)"
  type        = string
}

variable "aliases" {
  description = "List of domain aliases for CloudFront"
  type        = list(string)
}

variable "certificate_arn" {
  description = "ARN of ACM certificate (must be in us-east-1)"
  type        = string
}

variable "price_class" {
  description = "CloudFront price class"
  type        = string
  default     = "PriceClass_100" # US, Canada, Europe only - cheapest
}

variable "force_destroy" {
  description = "Allow destroying bucket with contents"
  type        = bool
  default     = false
}

variable "enable_versioning" {
  description = "Enable S3 bucket versioning"
  type        = bool
  default     = false
}

variable "create_security_headers_policy" {
  description = "Create a new security headers policy"
  type        = bool
  default     = true
}

variable "security_headers_policy_id" {
  description = "Existing security headers policy ID (if not creating new)"
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
