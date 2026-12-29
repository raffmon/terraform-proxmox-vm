#!/bin/sh
# Usage: sh .github/scripts/next-version.test.sh
set -u
script="$(dirname "$0")/next-version.sh"
failed=0

check() { # description, current tag, commit subjects, expected version
  actual=$(printf '%b\n' "$3" | sh "$script" "$2")
  if [ "$actual" != "$4" ]; then
    echo "FAIL: $1: expected '$4', got '$actual'"
    failed=1
  fi
}

check "first release"                    ""       "feat(vm): add module"                          "v0.1.0"
check "fix bumps patch"                  "v0.3.2" "fix(vm): correct tag order"                     "v0.3.3"
check "feat bumps minor, resets patch"   "v0.3.2" "feat(vm): add ipv6"                             "v0.4.0"
check "feat wins over fix"               "v0.3.2" "fix(vm): a\nfeat(vm): b\nfix(vm): c"            "v0.4.0"
check "breaking stays in v0"             "v0.3.2" "feat(disks)!: rename slot"                      "v0.4.0"
check "breaking fix is still breaking"   "v0.3.2" "fix(disks)!: rename slot"                       "v0.4.0"
check "breaking bumps major after v1"    "v1.3.2" "fix(vm): a\nrefactor(disks)!: rename slot"      "v2.0.0"
check "numbers are not compared as text" "v0.9.9" "feat(vm): a"                                    "v0.10.0"
check "other types do not release"       "v0.3.2" "docs(readme): fix typo\nci(release): add feat: x" ""
check "no commits"                       "v0.3.2" ""                                               ""

[ "$failed" -eq 0 ] && echo "ok"
exit "$failed"
