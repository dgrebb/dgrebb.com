#!/bin/bash
source $DGPATH/_scripts/functions.sh

backstopURL='http://localhost:3000/bd/html_report?remote'

# Environment selection
# $2: s=staging, p=production, v3s=v3-stg, v3p=v3-prd, default=local
# $3: (optional) reference override - s=stg, p=prd, gs=gh-stg, gp=gh-prd
if [ "$2" == "s" ]; then
    ENV=staging
elif [ "$2" == "p" ]; then
    ENV=production
elif [ "$2" == "v3s" ]; then
    ENV=v3-stg
elif [ "$2" == "v3p" ]; then
    ENV=v3-prd
else
    ENV=local
fi

# Optional reference environment override for cross-env comparisons
REF_ENV=""
if [ "$3" == "s" ]; then
    REF_ENV=stg
elif [ "$3" == "p" ]; then
    REF_ENV=prd
elif [ "$3" == "gs" ]; then
    REF_ENV=gh-stg
elif [ "$3" == "gp" ]; then
    REF_ENV=gh-prd
elif [ -n "$3" ]; then
    REF_ENV=$3
fi

echo "${ENV} is the environment"
if [ -n "$REF_ENV" ]; then
    echo "${REF_ENV} is the reference environment (override)"
fi

cd $DGPATH/../_ci/backstop
if [[ $1 == 'ref' ]]; then
    echo "Generating reference bitmaps for ${ENV}"
    if [[ $ENV == 'local' ]]; then
        # build the static frontend with STG
        dg f b s
        dg f s
    fi
    ENV=$ENV REF_ENVIRONMENT=$REF_ENV pnpm ref
elif [[ $1 == 'remote' ]]; then
    ENV=$ENV REF_ENVIRONMENT=$REF_ENV pnpm remote
elif [[ $1 == 'test' ]]; then
    if [[ $ENV == 'local' ]]; then
        # build the static frontend with STG
        dg f b s
    fi
    # serve the frontend and run backstop remote with pm2
    cdbackstop
    echo ''
    echo "Starting test for ${ENV}"
    echo ''
    pm2 kill
    ENV=$ENV REF_ENVIRONMENT=$REF_ENV sudo pnpm boot
    echo ''
    read -p 'Pausing for backstop remote startup...' -t 5
    echo ''
    echo 'Running tests...'
    backstopRunTests &
    pnpm mon
    # open $backstopURL
    pnpm stop
elif [[ $1 == 'test-now' ]]; then
    # serve the frontend and run backstop remote with pm2
    cdbackstop
    ENV=$ENV REF_ENVIRONMENT=$REF_ENV pnpm boot
    echo ''
    read -p 'Pausing for backstop remote startup...' -t 5
    echo ''
    echo 'Running tests...'
    backstopRunTests &
    pnpm mon
    # open $backstopURL
    pnpm stop
elif [[ $1 == 'approve' ]]; then
    ENV=$ENV pnpm approve
else
    echo "Do you know what you're doing? Double check."
    echo ""
    echo "Usage: dg backstop <command> <env> [ref_override]"
    echo ""
    echo "Commands: ref, remote, test, test-now, approve"
    echo ""
    echo "Environments:"
    echo "  (none) = local"
    echo "  s      = staging (stg.dgrebb.com)"
    echo "  p      = production (www.dgrebb.com)"
    echo "  v3s    = v3 staging (v3.stg.dgrebb.com)"
    echo "  v3p    = v3 production (v3.dgrebb.com)"
    echo ""
    echo "Reference override (optional 3rd arg):"
    echo "  s   = stg refs"
    echo "  p   = prd refs"
    echo "  gs  = gh-stg refs"
    echo "  gp  = gh-prd refs"
    echo ""
    echo "Examples:"
    echo "  dg backstop test v3s       # Test v3.stg against stg refs (default)"
    echo "  dg backstop test v3p gp    # Test v3.dgrebb.com against gh-prd refs"
    echo "  dg backstop test s p       # Test stg.dgrebb.com against prd refs"
fi
