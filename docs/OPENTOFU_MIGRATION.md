# OpenTofu Migration & V3 Infrastructure

Step-by-step commands to migrate from Terraform to OpenTofu and deploy new SSG infrastructure.

---

## Prerequisites

### 1. Install OpenTofu

```bash
# macOS
brew install opentofu

# Verify
tofu --version
```

### 2. Verify pass secrets are configured

```bash
# Test credentials are available
pass dg/aws/id
pass dg/aws/secret
pass dg/aws/region
pass dg/basedomain
```

---

## Part 1: Sync Existing Terraform State

Before any changes, ensure existing infrastructure can still be managed.

### 1.1 Initialize existing stg environment

```bash
# Set environment
cd _tf/stg

# Create backend config
cat > backend.hcl << EOF
bucket = "$(pass dg/aws/stg/state-bucket)"
region = "$(pass dg/aws/region)"
key    = "terraform.tfstate"
EOF

# Export TF vars
export TF_VAR_aws_access_key=$(pass dg/aws/id)
export TF_VAR_aws_secret_key=$(pass dg/aws/secret)
export TF_VAR_region=$(pass dg/aws/region)
export TF_VAR_basedomain=$(pass dg/basedomain)
export TF_VAR_domain=$(pass dg/www/domain)
export TF_VAR_cmsdomain=$(pass dg/cms/domain)
export TF_VAR_cdndomain=$(pass dg/www/cdndomain)
export TF_VAR_dashed_domain=$(pass dg/www/dashed-domain)
export TF_VAR_dashed_cmsdomain=$(pass dg/cms/dashed-domain)
export TF_VAR_dashed_cdndomain=$(pass dg/www/dashed-cdndomain)
export TF_VAR_db_password=$(pass dg/cms/db/password)
export TF_VAR_deployed_at=$(date +%s)

# Initialize
terraform init -backend-config=backend.hcl

# Plan (should show no changes if state is synced)
terraform plan
```

### 1.2 Initialize existing prd environment

```bash
cd _tf/prd

cat > backend.hcl << EOF
bucket = "$(pass dg/aws/prd/state-bucket)"
region = "$(pass dg/aws/region)"
key    = "terraform.tfstate"
EOF

# Same exports as above, then:
terraform init -backend-config=backend.hcl
terraform plan
```

**Expected result**: Both environments show "No changes" or only expected drift.

---

## Part 2: Migrate to OpenTofu

OpenTofu is a drop-in replacement. Same state, same providers, same syntax.

### 2.1 Verify OpenTofu works with existing state

```bash
cd _tf/stg

# OpenTofu uses same backend config
tofu init -backend-config=backend.hcl

# Should show same state
tofu plan
```

### 2.2 Add .terraform.lock.hcl to gitignore (if not already)

```bash
echo ".terraform.lock.hcl" >> .gitignore
echo ".terraform/" >> .gitignore
```

---

## Part 3: Create V3 SSG Infrastructure

New lean infrastructure for static site hosting.

### 3.1 Directory structure

```
_tofu/
├── modules/
│   ├── static-site/     # S3 + CloudFront + OAC
│   └── dns/             # Route53 records
├── environments/
│   ├── stg/             # v3.stg.dgrebb.com
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   ├── providers.tf
│   │   └── backend.tf
│   └── prod/            # v3.dgrebb.com  
│       └── (same files)
└── shared/
    └── providers.tf     # Provider versions
```

### 3.2 Create state buckets for v3 environments

```bash
# Create S3 buckets for v3 state (one-time manual step)
aws s3 mb s3://tofu-state-v3-stg-dgrebb-com --region us-east-1
aws s3 mb s3://tofu-state-v3-prd-dgrebb-com --region us-east-1

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket tofu-state-v3-stg-dgrebb-com \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-versioning \
  --bucket tofu-state-v3-prd-dgrebb-com \
  --versioning-configuration Status=Enabled
```

### 3.3 Initialize stg environment

```bash
cd _tofu/environments/stg

# Export vars (new v3 vars)
export TF_VAR_aws_access_key=$(pass dg/aws/id)
export TF_VAR_aws_secret_key=$(pass dg/aws/secret)
export TF_VAR_aws_region="us-east-1"
export TF_VAR_environment="stg"
export TF_VAR_domain="v3.stg.dgrebb.com"
export TF_VAR_root_domain="dgrebb.com"

# Initialize
tofu init

# Plan
tofu plan -out=plan.tfplan

# Review plan, then apply
tofu apply plan.tfplan
```

### 3.4 Initialize prod environment

```bash
cd _tofu/environments/prod

export TF_VAR_environment="prod"
export TF_VAR_domain="v3.dgrebb.com"

tofu init
tofu plan -out=plan.tfplan
tofu apply plan.tfplan
```

---

## Part 4: Deploy Static Site

### 4.1 Build SvelteKit

```bash
cd front

# Set API URL to existing CMS
export API_URL=https://cms.dgrebb.com

pnpm install
pnpm build
```

### 4.2 Deploy to v3.stg

```bash
# Get bucket name from tofu output
cd _tofu/environments/stg
S3_BUCKET=$(tofu output -raw s3_bucket_name)
CF_DIST=$(tofu output -raw cloudfront_distribution_id)

# Sync build
aws s3 sync ../../../front/build s3://$S3_BUCKET --delete

# Invalidate cache
aws cloudfront create-invalidation \
  --distribution-id $CF_DIST \
  --paths "/*"
```

### 4.3 Verify

```bash
# Should return 200
curl -I https://v3.stg.dgrebb.com

# Open in browser
open https://v3.stg.dgrebb.com
```

---

## Part 5: CLI Commands

### 5.1 New dg commands for OpenTofu

```bash
# STG environment
dg tofu stg init      # Initialize
dg tofu stg plan      # Plan changes
dg tofu stg apply     # Apply changes
dg tofu stg destroy   # Destroy (careful!)
dg tofu stg output    # Show outputs

# PROD environment  
dg tofu prod init
dg tofu prod plan
dg tofu prod apply

# Deploy static site
dg tofu stg deploy    # Build + sync + invalidate
dg tofu prod deploy
```

### 5.2 Keep old tf commands working

```bash
# Old environments (terraform)
dg tf stg plan        # Existing stg.dgrebb.com
dg tf prd plan        # Existing www.dgrebb.com

# New environments (opentofu)
dg tofu stg plan      # New v3.stg.dgrebb.com
dg tofu prod plan     # New v3.dgrebb.com
```

---

## Part 6: Cutover (Future)

When v3 is proven stable:

### 6.1 Update CloudFront aliases

```bash
cd _tofu/environments/prod

# Edit variables to add www.dgrebb.com and dgrebb.com aliases
# Then apply
tofu plan
tofu apply
```

### 6.2 Update Route53

```bash
# Point apex and www to new CloudFront
# (handled by tofu apply if DNS module is configured)
```

### 6.3 Teardown old infrastructure

```bash
cd _tf/stg
terraform destroy -target=module.containers
terraform destroy -target=module.database
terraform destroy -target=module.scaling
# ... etc
```

---

## Quick Reference

| Task | Command |
|------|---------|
| Init v3 stg | `dg tofu stg init` |
| Plan v3 stg | `dg tofu stg plan` |
| Apply v3 stg | `dg tofu stg apply` |
| Deploy to v3 stg | `dg tofu stg deploy` |
| Check old stg state | `dg tf stg plan` |
| Check old prd state | `dg tf prd plan` |

---

## Troubleshooting

### State lock error

```bash
# If state is locked, force unlock (use carefully)
tofu force-unlock <LOCK_ID>
```

### Provider version mismatch

```bash
# Upgrade providers
tofu init -upgrade
```

### Backend config issues

```bash
# Reconfigure backend
tofu init -reconfigure
```
