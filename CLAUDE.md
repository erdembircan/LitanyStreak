# CLAUDE.md

`README.md` describes the addon, its commands and how to release it.

## Checks

No CI runs on pull requests or on `main`. **You run the checks:**

- Before you call a code change done, run `tools/verify/verify.sh` and fix what fails. Never skip a check or weaken a test to get it to pass.
- To open or merge a pull request, or push to `main`: commit, run `tools/verify/verify.sh`, push the branch, then open or merge, each in a command of its own. A pass counts only for the exact code it ran on, so review fixes and merges from `main` need a new one.
- `.claude/hooks/pull-request-gate.sh` blocks those steps without a pass and says what to do. Do what it says; never look for a way around it or write a pass by hand. If the gate itself is wrong, tell the maintainer.
- When you open a pull request, say in its description that the checks passed, and what you could not check.
- `tests/acceptance/` belongs to the maintainer. If one of those tests looks wrong, say so instead of changing it.

GitHub Actions only does releases, when a `v*` tag is pushed.
