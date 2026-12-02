// Single place to rename the product. "hookgeek" is a provisional name; if it
// changes, update this file and do a project-wide search/replace for the same
// string (README, package.json "name" fields, Dockerfile image tags, the Mac
// app's PRODUCT_NAME / bundle id in mac/project.yml, and docker-compose.yml
// service names).
export const APP_NAME = "hookgeek";

// Prefix on every minted API key, so a leaked key is recognisable at a glance.
export const API_KEY_PREFIX = "hg_";

// Prefix on every listener's public ingest token (/hook/<token>).
export const LISTENER_TOKEN_PREFIX = "wh_";
