# V3 Production Environment
# SSG-only infrastructure: S3 + CloudFront + Route53
# Target: v3.dgrebb.com (future: www.dgrebb.com, dgrebb.com)

locals {
  bucket_name = replace(var.domain, ".", "-")

  tags = {
    Domain      = var.domain
    Environment = var.environment
  }
}

# -----------------------------------------------------------------------------
# DNS & Certificate
# -----------------------------------------------------------------------------

module "dns" {
  source = "../../modules/dns"

  domain                    = var.domain
  root_domain               = var.root_domain
  record_domains            = [var.domain]
  cloudfront_domain_name    = module.site.cloudfront_domain_name
  cloudfront_hosted_zone_id = module.site.cloudfront_hosted_zone_id
  create_certificate        = true
  certificate_sans          = []
  tags                      = local.tags
}

# -----------------------------------------------------------------------------
# Static Site (S3 + CloudFront)
# -----------------------------------------------------------------------------

module "site" {
  source = "../../modules/static-site"

  domain          = var.domain
  bucket_name     = local.bucket_name
  aliases         = [var.domain]
  certificate_arn = module.dns.certificate_arn
  price_class     = "PriceClass_100"
  force_destroy   = false # production protected
  enable_versioning = true # protect against accidental overwrites

  create_security_headers_policy = true

  tags = local.tags

  depends_on = [module.dns]
}
