#!/bin/bash
# Runs every check a pull request needs. If everything is committed, it records that this exact
# code passed, which is what the gate (gate.mjs) asks for. From anywhere in the project:
#   tools/verify/verify.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

# The same packager as in .github/workflows/release.yml. Update both together.
PACKAGER=01e8631a69c69d7654c788d152630d5fed9e3812 # v2.7.0

fail() { echo "Failed: $*" >&2; exit 1; }
first_of() { local name; for name in "$@"; do command -v "$name" && return; done; return 1; }
tree() { git rev-parse 'HEAD^{tree}'; }
clean() { [ -z "$(git status --porcelain)" ]; }

lua=$(first_of luajit lua5.1) || fail "there is no luajit or lua5.1 (brew install luajit)"
command -v luacheck > /dev/null || fail "there is no luacheck (brew install luacheck)"
# macOS comes with bash 3.2, which the packager refuses
new_bash=
for candidate in bash /opt/homebrew/bin/bash /usr/local/bin/bash; do
	# shellcheck disable=SC2016
	if "$candidate" -c '((BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] >= 403))' 2> /dev/null; then
		new_bash=$candidate
		break
	fi
done
[ -n "$new_bash" ] || fail "the packager needs bash 4.3 or newer (brew install bash)"

was_clean=no
if clean; then was_clean=yes; fi
before=$(tree)

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
shared=$(cd "$(git rev-parse --git-common-dir)" && pwd)

lint() {
	# Only this checkout's files: worktrees may sit inside the project folder
	git ls-files -z --cached --others --exclude-standard '*.lua' | xargs -0 luacheck -q
}
license() { npx -y license-wizard@1.3.0 --verify --strict; }
package() {
	local packager="$shared/litany-packager/$PACKAGER.sh"
	if [ ! -f "$packager" ]; then
		mkdir -p "$(dirname "$packager")"
		curl -fsSL "https://raw.githubusercontent.com/BigWigsMods/packager/$PACKAGER/release.sh" -o "$work/packager"
		mv "$work/packager" "$packager"
	fi
	# A clone of the last commit, because the packager does not know worktrees. -d uploads nothing.
	git clone --quiet . "$work/clone"
	git -C "$work/clone" remote set-url origin "$(git remote get-url origin)"
	(cd "$work/clone" && "$new_bash" "$packager" -d)
	(cd "$work/clone/LitanyStreak" && find . -type f | sed 's|^\./||'; echo LICENSE; echo CHANGELOG.md) | sort > "$work/expected"
	unzip -Z1 "$work"/clone/.release/*.zip | grep -v '/$' | sed 's|^LitanyStreak/||' | sort > "$work/packed"
	diff "$work/expected" "$work/packed" || fail "the zip should hold the addon and nothing else"
	if grep -r '@project-version@' "$work/clone/.release/LitanyStreak/LitanyStreak.toc"; then fail "the zip has no version"; fi
}

# The checks do not depend on each other, so they run at the same time
names=() pids=()
check() {
	local name=$1
	shift
	(set -e; "$@") > "$work/${#names[@]}.log" 2>&1 &
	names+=("$name") pids+=($!)
}
check "luacheck" lint
for test in tests/run.lua tests/acceptance/*.lua; do check "$test" "$lua" "$test"; done
check "the gate's tests" node --test tools/verify/gate.test.mjs
check "license" license
check "trial package of the last commit" package

failed=no
for at in "${!names[@]}"; do
	if wait "${pids[$at]}"; then
		echo "passed: ${names[$at]}"
	else
		failed=yes
		echo "FAILED: ${names[$at]}"
		sed 's/^/    /' "$work/$at.log"
	fi
done
[ "$failed" = no ] || exit 1

echo
if [ "$was_clean" = yes ] && clean && [ "$before" = "$(tree)" ]; then
	mkdir -p "$shared/litany-passes"
	touch "$shared/litany-passes/$before"
	echo "Every check passed. Recorded for $(git rev-parse --short HEAD)."
else
	echo "Every check passed, but no pass was recorded: there are uncommitted changes. Commit them and run this again before opening or merging a pull request."
fi
