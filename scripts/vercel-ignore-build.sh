#!/usr/bin/env bash
# Vercel's "Ignored Build Step" (vercel.json ignoreCommand).
# Exit 0 skips the deployment, exit 1 builds it.
#
# Every deployment stores its own copy of public/ (about 71 MB of card images),
# so needless deployments are what makes Vercel's deployment storage grow.

# What to compare with. Comparing with the parent commit (HEAD^) alone is not
# enough: when a code commit and a data commit reach Vercel in one push, only
# the newest is checked, and a data-only newest commit would skip the code.
# So compare with the last commit Vercel deployed for this branch
# (VERCEL_GIT_PREVIOUS_SHA). If that is missing: production falls back to the
# parent (on main that is a whole merged pull request); a preview falls back to
# where the branch left main. If nothing can be found, build to be safe.
base="$VERCEL_GIT_PREVIOUS_SHA"
if [ -z "$base" ] || ! git cat-file -e "$base^{commit}" 2>/dev/null; then
  if [ "$VERCEL_ENV" = "production" ]; then
    base=$(git rev-parse --verify --quiet HEAD^) || base=""
  else
    base=$(git merge-base HEAD origin/main 2>/dev/null) || base=""
  fi
fi
if [ -z "$base" ]; then
  echo "Nothing to compare with: building to be safe."
  exit 1
fi
echo "Comparing with $base."

# Season-data-only changes never change what visitors see: the data is
# only read by the capture job, which commits the images afterwards.
if git diff "$base" HEAD --quiet -- . ':(exclude)data/seasons'; then
  echo "Only season data changed: skipping deployment."
  exit 0
fi

# On a branch preview, changes that only re-bake card images (and their
# manifests) add a full new image set to storage without testing any code.
# Production still deploys them, since that is how new images go live.
if [ "$VERCEL_ENV" = "preview" ] &&
  git diff "$base" HEAD --quiet -- . ':(exclude)data/seasons' ':(exclude)public/card-snapshots'; then
  echo "Preview with only card-image changes: skipping deployment."
  exit 0
fi

exit 1
