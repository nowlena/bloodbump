#!/bin/sh
# Checks and builds the website, and puts it on bloodbump.com. Needs blood and Node.js on PATH.
# Usage: scripts/deploy-site.sh [--dry-run]
#
# Reads CLOUDFLARE_API_TOKEN, and the account from CLOUDFLARE_ACCOUNT_ID or, without that,
# CLOUDFLARE_DEFAULT_ACCOUNT_ID. When no token is set, reads them from .env: see .env.example.
# A dry run needs neither, and uploads nothing.
set -eu
cd "$(dirname "$0")/.."

case "$*" in
    "")
        if [ -z "${CLOUDFLARE_API_TOKEN:-}" ] && [ -f .env ]; then . ./.env; fi
        : "${CLOUDFLARE_API_TOKEN:?Set it, or copy .env.example to .env and fill it in. Nothing was deployed.}"
        CLOUDFLARE_ACCOUNT_ID=${CLOUDFLARE_ACCOUNT_ID:-${CLOUDFLARE_DEFAULT_ACCOUNT_ID:-}}
        : "${CLOUDFLARE_ACCOUNT_ID:?Set it, or add it to .env. Nothing was deployed.}"
        export CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID ;;
    --dry-run) ;;
    *) echo "Usage: scripts/deploy-site.sh [--dry-run]" >&2; exit 2 ;;
esac

(cd site && blood pkg fetch && blood check && blood test && blood lint && blood build site.main -o ../build-site)
# The build leaves files of earlier builds in place, and everything in this folder gets published.
rm -rf site/dist
./build-site

cd site
export WRANGLER_SEND_METRICS=false
npx --yes wrangler@4.177.0 deploy "$@"
# www.bloodbump.com only forwards to the site.
npx --yes wrangler@4.177.0 deploy --config www/wrangler.jsonc "$@"
