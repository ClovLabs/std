#!/usr/bin/env bash
set -eo pipefail

# Required env: PKG_NAME, PKG_DIR, VERSION, TAG, REPO
# Runs from the repo root. Writes /tmp/changelog.md.

# Strict semver only: PKG_NAME@X.Y.Z — excludes any prerelease suffix
LAST_TAG=$(git tag --list "${PKG_NAME}@*" --sort=-version:refname \
  | grep -E '^.+@[0-9]+\.[0-9]+\.[0-9]+$' \
  | head -n1 || true)

if [ -n "$LAST_TAG" ]; then
  COMMITS=$(git log "${LAST_TAG}..HEAD" --pretty=format:"%s (%h)" -- "${PKG_DIR}/")
else
  COMMITS=$(git log --pretty=format:"%s (%h)" -- "${PKG_DIR}/")
fi

if [ -z "$COMMITS" ]; then
  echo "- Release ${VERSION}" > /tmp/changelog.md
else
  # Grouped by conventional commit type, anything else under Other
  REST=$COMMITS
  while read -r TYPE TITLE; do
    GROUP=$(grep -a "^$TYPE" <<< "$REST" || true)
    REST=$(grep -av "^$TYPE" <<< "$REST" || true)
    if [ -n "$GROUP" ]; then printf '### %s\n\n%s\n\n' "$TITLE" "$(sed 's/^/- /' <<< "$GROUP")"; fi
  done > /tmp/changelog.md << 'EOF'
feat 🚀 Features
fix 🐛 Bug Fixes
perf ⚡ Performance
refactor ♻️ Refactors
docs 📚 Documentation
test 🧪 Tests
build 🏗️ Build
style 🎨 Style
ci 🔧 CI
chore 🧹 Chores
. 📝 Other
EOF
fi

# Truncate if exceeding GitHub Release body limit (125 000 chars)
MAX_CHARS=124000
if [ "$(wc -c < /tmp/changelog.md)" -gt "$MAX_CHARS" ]; then
  head -c "$MAX_CHARS" /tmp/changelog.md > /tmp/changelog_trimmed.md
  printf "\n\n---\n*Changelog truncated — see [full diff](https://github.com/%s/compare/%s...%s) for all changes.*\n" \
    "$REPO" \
    "${LAST_TAG:-$(git rev-list --max-parents=0 HEAD | head -1)}" \
    "$TAG" >> /tmp/changelog_trimmed.md
  mv /tmp/changelog_trimmed.md /tmp/changelog.md
fi
