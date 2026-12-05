output "s3_bucket_name" {
  description = "Name of the S3 bucket"
  value       = aws_s3_bucket.site.id
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.site.arn
}

output "s3_bucket_regional_domain" {
  description = "Regional domain name of S3 bucket"
  value       = aws_s3_bucket.site.bucket_regional_domain_name
}

output "cloudfront_distribution_id" {
  description = "ID of the CloudFront distribution"
  value       = aws_cloudfront_distribution.site.id
}

output "cloudfront_distribution_arn" {
  description = "ARN of the CloudFront distribution"
  value       = aws_cloudfront_distribution.site.arn
}

output "cloudfront_domain_name" {
  description = "Domain name of the CloudFront distribution"
  value       = aws_cloudfront_distribution.site.domain_name
}

output "cloudfront_hosted_zone_id" {
  description = "Hosted zone ID for CloudFront (for Route53 alias)"
  value       = aws_cloudfront_distribution.site.hosted_zone_id
}

output "security_headers_policy_id" {
  description = "ID of the security headers policy"
  value       = var.create_security_headers_policy ? aws_cloudfront_response_headers_policy.security[0].id : var.security_headers_policy_id
}
