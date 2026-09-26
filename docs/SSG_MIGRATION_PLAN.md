# SSG Migration Plan

## Strategy Overview

**Keep production CMS running** while we build the static pipeline. The current Strapi on ECS/RDS continues serving API endpoints for builds until we're fully cut over.

```
CURRENT STATE                         TARGET STATE
─────────────────────────────────────────────────────────────────────
                                      
┌──────────────┐                      ┌──────────────┐
│   Route53    │                      │   Route53    │
│ www.dgrebb   │                      │ www.dgrebb   │
└──────┬───────┘                      └──────┬───────┘
       │                                     │
       ▼                                     ▼
┌──────────────┐  ┌──────────────┐    ┌──────────────┐
│  CloudFront  │  │  CloudFront  │    │  CloudFront  │ (single)
│  (www)       │  │  (uploads)   │    │  (www+assets)│
└──────┬───────┘  └──────┬───────┘    └──────┬───────┘
       │                 │                   │
       ▼                 ▼                   ▼
┌──────────────┐  ┌──────────────┐    ┌──────────────┐
│  S3 (static) │  │  S3 (media)  │    │  S3 (single) │
└──────────────┘  └──────────────┘    │  HTML+assets │
                                      └──────────────┘
┌─────────────────────────────────┐
│           VPC                    │   ← DELETED
│  ALB → ECS Fargate → RDS        │
│  (Strapi)      (PostgreSQL)     │
└─────────────────────────────────┘

Monthly: ~$50-85                      Monthly: ~$3-6
```

---

## What We're Keeping vs Deleting

### KEEP
| Resource | Why |
|----------|-----|
| **S3** (1 bucket) | Static site + assets |
| **CloudFront** (1 distribution) | HTTPS, caching, security headers, video delivery |
| **Route53** | DNS |
| **ACM certs** | TLS |
| **Terraform state bucket** | State management |

### DELETE (after cutover)
| Resource | Current Cost |
|----------|-------------|
| RDS PostgreSQL | ~$15-25/mo |
| ECS Fargate | ~$10-20/mo |
| ALB | ~$16-25/mo |
| VPC + subnets | minimal |
| Security groups | $0 |
| 2nd CloudFront (uploads) | ~$2-5/mo |
| 2nd S3 bucket (uploads) | ~$1/mo |

---

## Work Streams

### Stream A: Build Pipeline (SvelteKit → S3)

Build the static generation pipeline that fetches from existing prod CMS.

```
GitHub Actions
     │
     ├─► Checkout repo
     ├─► Install deps (pnpm)
     ├─► Build SvelteKit
     │      └─► Fetches from https://cms.dgrebb.com (existing prod)
     ├─► Sync build/ to S3
     └─► Invalidate CloudFront
```

**Tasks:**
- [ ] A1. Create new S3 bucket for beta site
- [ ] A2. Create CloudFront distribution for beta.dgrebb.com
- [ ] A3. Create ACM cert for beta.dgrebb.com
- [ ] A4. Create Route53 record for beta.dgrebb.com
- [ ] A5. Create GitHub Actions workflow for SSG deploy
- [ ] A6. Test: push triggers build, site appears at beta.dgrebb.com

### Stream B: Asset Migration

Get uploads/media into the static build.

**Option 1: Bake into build** (recommended for your content volume)
```
Build step:
  1. Fetch all media URLs from Strapi
  2. Download to front/static/uploads/
  3. Rewrite content URLs: cdn.dgrebb.com/uploads/* → /uploads/*
  4. Build includes everything
```

**Option 2: Keep separate CDN for video**
```
Large videos stay on cdn.dgrebb.com
Images bake into static build
```

**Tasks:**
- [ ] B1. Audit current uploads (count, total size, video vs images)
- [ ] B2. Create build script to download/sync uploads
- [ ] B3. Update URL rewriting in build process
- [ ] B4. Decide: video on separate CDN or baked in?

### Stream C: DNS Cutover

Swap www and apex to point at new static infrastructure.

**Tasks:**
- [ ] C1. Validate beta site thoroughly (checklist below)
- [ ] C2. Update CloudFront aliases: add www.dgrebb.com, dgrebb.com
- [ ] C3. Update Route53 A records for www and apex
- [ ] C4. Invalidate CloudFront cache
- [ ] C5. Monitor for 24-48 hours

### Stream D: Teardown Old Infrastructure

After cutover is stable, remove old resources.

**Tasks:**
- [ ] D1. Backup RDS (final snapshot)
- [ ] D2. Export Strapi content (backup for future)
- [ ] D3. Scale ECS service to 0
- [ ] D4. terraform destroy containers module
- [ ] D5. terraform destroy database module
- [ ] D6. terraform destroy scaling module (ALB)
- [ ] D7. Clean up VPC resources
- [ ] D8. Remove old uploads CDN + bucket (if not keeping for video)

---

## Detailed Steps

### A1-A4: Beta Infrastructure (Terraform)

Create `_tf/beta/` directory:

```hcl
# _tf/beta/main.tf

locals {
  domain        = "beta.dgrebb.com"
  dashed_domain = "beta-dgrebb-com"
}

# S3 Bucket
resource "aws_s3_bucket" "static" {
  bucket = local.dashed_domain
}

resource "aws_s3_bucket_policy" "static" {
  bucket = aws_s3_bucket.static.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "CloudFrontAccess"
      Effect    = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.static.arn}/*"
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = aws_cloudfront_distribution.static.arn
        }
      }
    }]
  })
}

# CloudFront Origin Access Control
resource "aws_cloudfront_origin_access_control" "static" {
  name                              = local.dashed_domain
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# ACM Certificate (must be in us-east-1)
resource "aws_acm_certificate" "beta" {
  provider          = aws.us_east_1
  domain_name       = local.domain
  validation_method = "DNS"
  
  lifecycle {
    create_before_destroy = true
  }
}

# CloudFront Distribution
resource "aws_cloudfront_distribution" "static" {
  enabled             = true
  default_root_object = "index.html"
  aliases             = [local.domain]
  price_class         = "PriceClass_100"
  
  origin {
    domain_name              = aws_s3_bucket.static.bucket_regional_domain_name
    origin_id                = "S3"
    origin_access_control_id = aws_cloudfront_origin_access_control.static.id
  }
  
  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "S3"
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    
    cache_policy_id          = "658327ea-f89d-4fab-a63d-7e88639e58f6" # CachingOptimized
    origin_request_policy_id = "88a5eaf4-2fd4-4709-b370-b4c650ea3fcf" # CORS-S3Origin
  }
  
  # SPA fallback - try /path/index.html
  custom_error_response {
    error_code         = 403
    response_code      = 200
    response_page_path = "/index.html"
  }
  
  custom_error_response {
    error_code         = 404
    response_code      = 404
    response_page_path = "/404/index.html"
  }
  
  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate.beta.arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }
  
  restrictions {
    geo_restriction { restriction_type = "none" }
  }
}

# Route53 Record
resource "aws_route53_record" "beta" {
  zone_id = data.aws_route53_zone.main.zone_id
  name    = local.domain
  type    = "A"
  
  alias {
    name                   = aws_cloudfront_distribution.static.domain_name
    zone_id                = aws_cloudfront_distribution.static.hosted_zone_id
    evaluate_target_health = false
  }
}

output "cloudfront_distribution_id" {
  value = aws_cloudfront_distribution.static.id
}

output "s3_bucket" {
  value = aws_s3_bucket.static.id
}
```

### A5: GitHub Actions Deploy Workflow

```yaml
# .github/workflows/deploy-ssg.yml
name: 🚀 Deploy SSG

on:
  push:
    branches: [main]
  workflow_dispatch:

env:
  NODE_VERSION: 24
  PNPM_VERSION: 11
  # Point at existing prod CMS during transition
  API_URL: https://cms.dgrebb.com

jobs:
  build-deploy:
    runs-on: ubuntu-latest
    environment: beta  # or production later
    
    steps:
      - name: Checkout
        uses: actions/checkout@v4
      
      - name: Setup pnpm
        uses: pnpm/action-setup@v4
        with:
          version: ${{ env.PNPM_VERSION }}
      
      - name: Setup Node
        uses: actions/setup-node@v4
        with:
          node-version: ${{ env.NODE_VERSION }}
          cache: pnpm
          cache-dependency-path: front/pnpm-lock.yaml
      
      - name: Install dependencies
        working-directory: front
        run: pnpm install --frozen-lockfile
      
      - name: Build
        working-directory: front
        run: pnpm build
        env:
          API_URL: ${{ env.API_URL }}
      
      - name: Configure AWS
        uses: aws-actions/configure-aws-credentials@v4
        with:
          aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
          aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
          aws-region: us-east-1
      
      - name: Deploy to S3
        run: |
          # Immutable assets (hashed filenames)
          aws s3 sync front/build/_app s3://${{ vars.S3_BUCKET }}/_app \
            --delete \
            --cache-control "max-age=31536000,immutable"
          
          # HTML and other files
          aws s3 sync front/build s3://${{ vars.S3_BUCKET }} \
            --delete \
            --cache-control "max-age=0,must-revalidate" \
            --exclude "_app/*"
      
      - name: Invalidate CloudFront
        run: |
          aws cloudfront create-invalidation \
            --distribution-id ${{ vars.CLOUDFRONT_DISTRIBUTION_ID }} \
            --paths "/*"
```

---

## Validation Checklist (Stream C1)

Before DNS cutover, verify at beta.dgrebb.com:

### Functionality
- [ ] Homepage loads
- [ ] All navigation links work
- [ ] Blog posts render with content
- [ ] CV/portfolio pages render
- [ ] Images load correctly
- [ ] Videos play (if applicable)
- [ ] 404 page works
- [ ] Category/tag pages work

### Technical
- [ ] HTTPS working (valid cert)
- [ ] Security headers present (CSP, HSTS, etc.)
- [ ] No mixed content warnings
- [ ] No console errors
- [ ] Lighthouse score acceptable
- [ ] Mobile responsive

### SEO
- [ ] Meta tags present
- [ ] sitemap.xml accessible
- [ ] robots.txt correct

---

## Timeline

| Stream | Task | Dependency | Effort |
|--------|------|------------|--------|
| A | Beta infrastructure | None | 2-3 hours |
| A | GHA workflow | A infra | 1-2 hours |
| B | Asset migration | A workflow | 2-4 hours |
| C | Validation | A+B complete | 1-2 hours |
| C | DNS cutover | Validation pass | 30 min |
| D | Teardown | C stable 24-48h | 1-2 hours |

**Total: ~8-14 hours of work, spread over a few sessions**

---

## Future: CMS Strategy

Once static pipeline is working, decide on CMS future:

| Option | Pros | Cons |
|--------|------|------|
| **Keep Strapi on cheap hosting** (Fly.io, Railway) | Familiar UI, minimal changes | Still paying ~$5-15/mo |
| **Run Strapi locally only** | Free, full control | Must have laptop to edit |
| **Export to JSON, edit files** | Free, version controlled | No UI for relationships |
| **Move to git-based CMS** (Keystatic, TinaCMS) | UI + git + free | Migration effort |

This decision can wait until after the static pipeline is proven.

---

## Quick Reference: What's What

```
CURRENT INFRA (keep running during migration)
├── cms.dgrebb.com      → ALB → ECS Fargate → RDS
├── cdn.dgrebb.com      → CloudFront → S3 (uploads)
├── www.dgrebb.com      → CloudFront → S3 (static site)
└── reports.dgrebb.com  → CloudFront → S3 (reports)

NEW INFRA (build this)
└── beta.dgrebb.com     → CloudFront → S3 (SSG + assets)

AFTER CUTOVER (delete old)
├── ALB, ECS, RDS, VPC  → DELETE
├── cdn.dgrebb.com      → DELETE (or keep for video)
└── www.dgrebb.com      → Point to new S3
```
