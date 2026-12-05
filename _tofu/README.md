# OpenTofu V3 Infrastructure

Modern SSG infrastructure for dgrebb.com using OpenTofu (Terraform fork).

## Structure

```
_tofu/
├── modules/
│   ├── static-site/     # S3 + CloudFront + OAC + security headers
│   └── dns/             # Route53 + ACM certificate
├── environments/
│   ├── stg/             # v3.stg.dgrebb.com
│   └── prod/            # v3.dgrebb.com
└── shared/
    └── providers.tf     # Shared provider versions
```

## Quick Start

```bash
# Install OpenTofu (macOS)
brew install opentofu

# Initialize staging
dg tofu stg init

# Plan changes
dg tofu stg plan

# Apply
dg tofu stg apply

# Deploy static site
dg tofu stg deploy
```

## Environments

| Environment | Domain | State Bucket |
|-------------|--------|--------------|
| stg | v3.stg.dgrebb.com | tofu-state-v3-stg-dgrebb-com |
| prod | v3.dgrebb.com | tofu-state-v3-prd-dgrebb-com |

## CLI Commands

```bash
dg tofu <env> init          # Initialize backend + providers
dg tofu <env> plan          # Show planned changes
dg tofu <env> apply         # Apply changes
dg tofu <env> destroy       # Destroy (careful!)
dg tofu <env> output        # Show all outputs
dg tofu <env> output <name> # Show specific output
dg tofu <env> deploy        # Build frontend + sync S3 + invalidate CF
```

## Module Details

### static-site

Creates:
- S3 bucket (private, with optional versioning)
- CloudFront distribution with OAC (Origin Access Control)
- Security headers policy (HSTS, CSP-ready, XSS protection)

### dns

Creates:
- ACM certificate with DNS validation
- Route53 A and AAAA alias records

## Cost Estimate

~$3-6/month for a low-traffic static site:
- S3: ~$0.50/month (storage + requests)
- CloudFront: ~$1-5/month (depends on traffic)
- Route53: $0.50/month (hosted zone)

## Migration Path

1. Deploy v3 infrastructure alongside existing v2
2. Test v3.stg.dgrebb.com
3. Test v3.dgrebb.com
4. Update CloudFront aliases to claim apex/www
5. Update Route53 to point to new CloudFront
6. Decommission old ECS/RDS infrastructure

See `docs/OPENTOFU_MIGRATION.md` for detailed steps.
