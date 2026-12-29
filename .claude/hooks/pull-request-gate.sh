#!/bin/bash
# Runs before Claude's tool calls and blocks one that opens or merges a pull request, or pushes to
# main, unless tools/verify/verify.sh has passed on that exact code. tools/verify/gate.mjs holds
# the rules. Claude Code lets a call through when a hook fails with any code but 2, so every
# failure here becomes a 2.
set -uo pipefail
input=$(cat)

# Most calls have nothing to do with GitHub: let them through without starting Node
grep -qE 'pull_request|auto_merge|gh|push' <<< "$input" || exit 0

node "$(dirname "${BASH_SOURCE[0]}")/../../tools/verify/gate.mjs" <<< "$input"
status=$?
[ "$status" -eq 0 ] && exit 0
[ "$status" -eq 2 ] || echo "The pull request gate itself failed, so this call was blocked. Fix tools/verify/gate.mjs, or ask the maintainer." >&2
exit 2
