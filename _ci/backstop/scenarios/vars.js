const env = process.env.ENVIRONMENT;
const refEnvOverride = process.env.REF_ENVIRONMENT;

let ID;
let URL;
let envDir;
let refDir;

switch (env) {
  case 'staging':
    ID = 'Staging';
    URL = 'https://stg.dgrebb.com';
    envDir = 'stg';
    refDir = 'stg';
    break;

  case 'gh-stg':
    ID = 'Github STG';
    URL = 'https://stg.dgrebb.com';
    envDir = 'gh-stg';
    refDir = 'gh-stg';
    break;

  case 'production':
    ID = 'Production';
    URL = 'https://www.dgrebb.com';
    envDir = 'prd';
    refDir = 'prd';
    break;

  case 'gh-prd':
    ID = 'Github PRD';
    URL = 'https://www.dgrebb.com';
    envDir = 'gh-prd';
    refDir = 'gh-prd';
    break;

  // V3 Migration Environments
  // These test v3 deployments against existing stg/prd reference images
  case 'v3-stg':
    ID = 'V3 STG';
    URL = 'https://v3.stg.dgrebb.com';
    envDir = 'v3-stg';
    refDir = 'stg';
    break;

  case 'gh-v3-stg':
    ID = 'Github V3 STG';
    URL = 'https://v3.stg.dgrebb.com';
    envDir = 'gh-v3-stg';
    refDir = 'gh-stg';
    break;

  case 'v3-prd':
    ID = 'V3 PRD';
    URL = 'https://v3.dgrebb.com';
    envDir = 'v3-prd';
    refDir = 'prd';
    break;

  case 'gh-v3-prd':
    ID = 'Github V3 PRD';
    URL = 'https://v3.dgrebb.com';
    envDir = 'gh-v3-prd';
    refDir = 'gh-prd';
    break;

  default:
    ID = 'Local';
    URL = 'https://local.dgrebb.com';
    envDir = 'local';
    refDir = 'local';
    break;
}

// Allow REF_ENVIRONMENT override for flexible cross-env comparisons
if (refEnvOverride) {
  refDir = refEnvOverride;
}

// Viewport Definitions
const xs = {
  label: 'xs',
  width: 320,
  height: 480,
};

const tallXS = {
  label: 'tall xs',
  width: 320,
  height: 568,
};

const sm = {
  label: 'sm',
  width: 375,
  height: 667,
};

const md = {
  label: 'md',
  width: 768,
  height: 1024,
};

const lg = {
  label: 'lg',
  width: 1024,
  height: 768,
};

const xl = {
  label: 'xl',
  width: 1280,
  height: 960,
};

const xxl = {
  label: '2xl',
  width: 1536,
  height: 1280,
};

module.exports = {
  ID: ID,
  URL: URL,
  envDir: envDir,
  refDir: refDir,
  allViewports: [xs, sm, md, lg, xl, xxl],
  upToSmallViewports: [xs],
  upToMediumViewports: [xs, sm],
  aboveSmallViewports: [md, lg, xl, xxl],
  xs: xs,
  tallXS: tallXS,
  sm: sm,
  md: md,
  lg: lg,
  xl: xl,
  xxl: xxl,
};
