#!/usr/bin/env bash
# Build the site with Hugo, upload it to S3 and invalidate CloudFront.
#
# Usage: AWS_PROFILE=personal scripts/deploy.sh
#
# Needs Hugo (extended) and Dart Sass on PATH (`sass`, or `dart-sass` from the snap);
# set HUGO=/path/to/hugo to use another binary. Files in the bucket that are no longer in the
# build (e.g. old fingerprinted CSS/JS) are listed first and only deleted after you confirm
# (or with DELETE=yes).
set -euo pipefail
cd "$(dirname "$0")/.."

BUCKET="gesek.org"
DISTRIBUTION_ID="E1OQIWH0YLL4GO"
HUGO="${HUGO:-hugo}"

: "${AWS_PROFILE:?Set AWS_PROFILE to the AWS CLI profile of the account that hosts gesek.org}"
export AWS_PROFILE

command -v "$HUGO" >/dev/null || { echo "Hugo not found (set HUGO=/path/to/hugo)" >&2; exit 1; }
# Hugo finds Dart Sass under either name.
command -v sass >/dev/null || command -v dart-sass >/dev/null ||
  { echo "Dart Sass ('sass' or 'dart-sass') not found on PATH; the theme's SCSS needs it" >&2; exit 1; }
command -v aws >/dev/null || { echo "AWS CLI not found" >&2; exit 1; }

if [ -n "$(git status --porcelain)" ]; then
  echo "Warning: uncommitted changes; deploying the working tree as it is." >&2
fi

# Fail early on expired/missing credentials, before building anything.
aws sts get-caller-identity --query Arn --output text

"$HUGO" --gc --minify --cleanDestinationDir --destination public

# Fingerprinted CSS/JS never change: cache for a year.
# Everything else (HTML, favicons, manifest): always revalidate, so a deploy shows up right away.
aws s3 sync public/css "s3://$BUCKET/css" --cache-control "public, max-age=31536000, immutable"
aws s3 sync public/js "s3://$BUCKET/js" --cache-control "public, max-age=31536000, immutable"
aws s3 sync public "s3://$BUCKET" --exclude "css/*" --exclude "js/*" --cache-control "no-cache"

# Files in the bucket that the build no longer produces.
stale=$(aws s3 sync public "s3://$BUCKET" --delete --dryrun | grep '^(dryrun) delete:' || true)
if [ -n "$stale" ]; then
  echo "In the bucket but not in the build:"
  echo "$stale" | sed 's/^(dryrun) delete: /  /'
  answer="${DELETE:-}"
  if [ -z "$answer" ] && [ -t 0 ]; then
    read -r -p "Delete them? [y/N] " answer
  fi
  case "$answer" in
    y | Y | yes) aws s3 sync public "s3://$BUCKET" --delete ;;
    *) echo "Kept them." ;;
  esac
fi

aws cloudfront create-invalidation --distribution-id "$DISTRIBUTION_ID" --paths "/*" \
  --query 'Invalidation.Id' --output text

echo "Deployed: https://gesek.org"
