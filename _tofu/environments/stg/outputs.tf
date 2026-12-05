output "s3_bucket_name" {
  description = "S3 bucket name for deployments"
  value       = module.site.s3_bucket_name
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID for cache invalidation"
  value       = module.site.cloudfront_distribution_id
}

output "cloudfront_domain_name" {
  description = "CloudFront distribution domain"
  value       = module.site.cloudfront_domain_name
}

output "site_url" {
  description = "Public URL of the site"
  value       = "https://${var.domain}"
}

output "deploy_command" {
  description = "Command to deploy to this environment"
  value       = "aws s3 sync ./front/build s3://${module.site.s3_bucket_name} --delete && aws cloudfront create-invalidation --distribution-id ${module.site.cloudfront_distribution_id} --paths '/*'"
}
