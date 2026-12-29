#!/bin/sh
# Prints the next version, or nothing when no release is due.
# Usage: git log --format=%s v0.1.0..HEAD | next-version.sh v0.1.0
#
# feat bumps minor and fix bumps patch. A breaking change, marked with "!" as in
# "feat(disks)!: ...", bumps major, or minor while the major version is 0:
# v1.0.0 is always tagged by hand.
set -eu

current=${1:-}
subjects=$(cat)

if [ -z "$current" ]; then
  echo "v0.1.0"
  exit 0
fi

has() { printf '%s\n' "$subjects" | grep -Eq "$1"; }

IFS=. read -r major minor patch <<EOF
${current#v}
EOF

if has '^[a-z]+(\([^)]*\))?!: '; then
  if [ "$major" -eq 0 ]; then bump=minor; else bump=major; fi
elif has '^feat(\([^)]*\))?: '; then
  bump="minor"
elif has '^fix(\([^)]*\))?: '; then
  bump="patch"
else
  exit 0
fi

case $bump in
  major) echo "v$((major + 1)).0.0" ;;
  minor) echo "v$major.$((minor + 1)).0" ;;
  patch) echo "v$major.$minor.$((patch + 1))" ;;
esac
