output "zone_id" {
  description = "Route53 zone ID"
  value       = data.aws_route53_zone.zone.zone_id
}

output "certificate_arn" {
  description = "ARN of the ACM certificate"
  value       = var.create_certificate ? aws_acm_certificate.site[0].arn : null
}

output "certificate_validation_complete" {
  description = "Whether certificate validation is complete"
  value       = var.create_certificate ? aws_acm_certificate_validation.site[0].id : null
}

output "record_fqdns" {
  description = "FQDNs of created records"
  value       = [for r in aws_route53_record.site : r.fqdn]
}
