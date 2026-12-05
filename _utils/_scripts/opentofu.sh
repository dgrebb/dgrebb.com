#!/bin/bash
source $DGPATH/_scripts/functions.sh

ENV=$1
TOFU_DIR=$DGPATH/../_tofu/environments/$ENV

if [ ! -d "$TOFU_DIR" ]; then
    printDgErr "Unknown environment: $ENV (expected stg or prod)"
    exit 1
fi

# Set up environment variables
setTofuEnv() {
    printDgMsg "Setting OpenTofu vars..."
    export TF_VAR_aws_access_key=$(pass dg/aws/id)
    export TF_VAR_aws_secret_key=$(pass dg/aws/secret)
    export TF_VAR_aws_region=$(pass dg/aws/region)
}

# Deploy static site to S3 + invalidate CloudFront
deployTofu() {
    setTofuEnv
    cd $TOFU_DIR

    printDgMsg "Getting deployment targets..."
    S3_BUCKET=$(tofu output -raw s3_bucket_name 2>/dev/null)
    CF_DIST=$(tofu output -raw cloudfront_distribution_id 2>/dev/null)

    if [ -z "$S3_BUCKET" ] || [ -z "$CF_DIST" ]; then
        printDgErr "Could not get outputs. Run 'dg tofu $ENV init' first."
        exit 1
    fi

    printDgMsg "Building frontend..."
    cd $DGPATH/../front
    pnpm build

    printDgMsg "Syncing to s3://$S3_BUCKET ..."
    aws s3 sync ./build s3://$S3_BUCKET --delete

    printDgMsg "Invalidating CloudFront cache..."
    aws cloudfront create-invalidation \
        --distribution-id $CF_DIST \
        --paths "/*"

    printDgMsg "Deployed to https://$(tofu -chdir=$TOFU_DIR output -raw site_url 2>/dev/null | sed 's|https://||')"
}

if [ $# -eq 0 ]; then
    printDgErr "Missing args for OpenTofu commands!"
    echo "Usage: dg tofu <env> <command>"
    echo ""
    echo "Environments: stg, prod"
    echo ""
    echo "Commands:"
    echo "  init      Initialize OpenTofu"
    echo "  plan      Show planned changes"
    echo "  apply     Apply changes"
    echo "  destroy   Destroy infrastructure"
    echo "  output    Show outputs"
    echo "  deploy    Build + sync + invalidate"
    exit 1
fi

while test "$2" != --; do
    cd $TOFU_DIR
    printDgMsg "Working with OpenTofu in --- ${ENV} --- environment!"
    case $2 in
    f | fmt | format)
        printDgMsg "Formatting..."
        tofu fmt -recursive $DGPATH/../_tofu
        break 2
        ;;
    v | val | validate)
        setTofuEnv
        printDgMsg "Validating..."
        tofu validate
        break 2
        ;;
    i | init)
        setTofuEnv
        printDgMsg "Initializing..."
        tofu init
        break 2
        ;;
    iu | init-upgrade)
        setTofuEnv
        printDgMsg "Upgrading providers..."
        tofu init -upgrade
        break 2
        ;;
    ir | init-reconfigure)
        setTofuEnv
        printDgMsg "Reconfiguring backend..."
        tofu init -reconfigure
        break 2
        ;;
    p | plan)
        setTofuEnv
        printDgMsg "Planning..."
        tofu plan
        break 2
        ;;
    po | plan-out)
        setTofuEnv
        printDgMsg "Planning to file..."
        tofu plan -out=plan.tfplan
        break 2
        ;;
    a | apply)
        setTofuEnv
        printDgMsg "Applying..."
        if [ -f plan.tfplan ]; then
            tofu apply plan.tfplan
            rm -f plan.tfplan
        else
            tofu apply
        fi
        break 2
        ;;
    at | apply-target)
        setTofuEnv
        printDgMsg "Applying target: $3"
        tofu apply -target=$3
        break 2
        ;;
    d | destroy)
        setTofuEnv
        printDgMsg "Destroying..."
        if [ -z $3 ]; then
            tofu destroy
        else
            tofu destroy -target=$3
        fi
        break 2
        ;;
    o | output)
        setTofuEnv
        if [ -z $3 ]; then
            tofu output
        else
            tofu output -raw $3
        fi
        break 2
        ;;
    deploy)
        deployTofu
        break 2
        ;;
    *)
        printDgErr "Unknown command: $2"
        echo "Valid commands: init, plan, apply, destroy, output, deploy"
        break 2
        ;;
    esac
done

err=$?
[[ $err != 0 ]] && exit $err
