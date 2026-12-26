// Tests for the pull request gate, on real git repositories in a temporary folder:
//   node --test tools/verify/gate.test.mjs
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { mkdirSync, mkdtempSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, describe, test } from "node:test";
import { fileURLToPath } from "node:url";

const HOOK = fileURLToPath(new URL("../../.claude/hooks/pull-request-gate.sh", import.meta.url));
const made = [];
after(() => made.forEach((dir) => rmSync(dir, { recursive: true, force: true })));
const folder = () => { const dir = realpathSync(mkdtempSync(join(tmpdir(), "gate-"))); made.push(dir); return dir; };

const run = (program, args, { cwd, input = "" } = {}) => new Promise((done) => {
	const child = execFile(program, args, { cwd, encoding: "utf8" }, (error, stdout, stderr) => done({ status: error ? error.code : 0, stdout, stderr }));
	child.stdin.on("error", () => {});
	child.stdin.end(input);
});
const git = async (cwd, ...args) => {
	const { status, stdout, stderr } = await run("git", ["-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false", ...args], { cwd });
	assert.equal(status, 0, stderr);
	return stdout.trim();
};

// A clone on the branch "work", pushed, with one commit more than main
async function setup() {
	const root = folder();
	const github = join(root, "LitanyStreak.git"), clone = join(root, "clone");
	const commit = async (name) => { writeFileSync(join(clone, name), name); await git(clone, "add", "."); await git(clone, "commit", "-qm", name); };
	const pass = async () => { const dir = join(clone, ".git/litany-passes"); mkdirSync(dir, { recursive: true }); writeFileSync(join(dir, await git(clone, "rev-parse", "HEAD^{tree}")), ""); };
	const call = async (tool_name, tool_input, cwd = clone) => {
		const { status, stderr } = await run(HOOK, [], { input: JSON.stringify({ tool_name, tool_input, cwd }) });
		return status === 0 ? "allowed" : `${status}: ${stderr}`;
	};
	const bash = (command, cwd) => call("Bash", { command }, cwd);
	await git(root, "init", "-q", "--bare", "-b", "main", github);
	await git(root, "clone", "-q", github, clone);
	await git(clone, "checkout", "-qb", "main");
	await commit("first");
	await git(clone, "push", "-q", "origin", "main");
	await git(clone, "checkout", "-qb", "work");
	await commit("second");
	await git(clone, "push", "-qu", "origin", "work", "work:refs/pull/7/head");
	return { github, clone, commit, pass, call, bash };
}

const GUARDED = [
	"gh pr create --title 'A title' --body b",
	"gh pr create --body \"$(cat <<'EOT'\nIt's (done)\nEOT\n)\"",
	"cd . && gh pr create --fill",
	"url=$(gh pr create --fill)",
	"echo \"$(gh pr create --fill)\"",
	"bash -c 'gh pr create --fill'",
	"gh api repos/erdembircan/LitanyStreak/pulls -f head=work -f base=main",
	"gh pr merge --squash",
	"gh pr merge 7 --squash --subject '[FIX]: x'",
	"gh pr merge work",
	"gh api -X PUT repos/{owner}/{repo}/pulls/7/merge",
	"git push origin HEAD:main",
	"git push origin work:refs/heads/main",
];
const FREE = [
	"git push",
	"git push -u origin work",
	"git push origin v1.0.0",
	"git status && git commit -m 'about gh pr merge' && git push -u origin HEAD:work",
	"echo 'gh pr merge 7'",
	"cat > notes <<'EOT'\ngh pr merge 7\nEOT",
	"gh pr view 7",
	"gh pr merge 7 --disable-auto",
	"gh pr merge 7 -R someone/other",
	"gh api repos/erdembircan/LitanyStreak/pulls",
];
describe("the pull request gate", { concurrency: true }, () => {
	for (const command of GUARDED) {
		test(`needs a pass: ${command.split("\n")[0]}`, async () => {
			const { bash, pass } = await setup();
			assert.match(await bash(command), /^2: The checks haven't passed/);
			await pass();
			assert.equal(await bash(command), "allowed");
		});
	}

	for (const command of FREE) {
		test(`is let through: ${command.split("\n")[0]}`, async () => {
			const { bash } = await setup();
			assert.equal(await bash(command), "allowed");
		});
	}

	test("GitHub's own tools need a pass too", async () => {
		const { call, pass } = await setup();
		const open = ["mcp__github__create_pull_request", { repo: "LitanyStreak", head: "work" }];
		const merge = ["mcp__github__merge_pull_request", { repo: "LitanyStreak", pullNumber: 7 }];
		for (const tool of [open, merge]) assert.match(await call(...tool), /haven't passed/);
		await pass();
		for (const tool of [open, merge]) assert.equal(await call(...tool), "allowed");
		assert.equal(await call("mcp__github__merge_pull_request", { repo: "other", pullNumber: 1 }), "allowed");
	});

	test("any later change needs a new pass", async () => {
		const { bash, clone, commit, pass } = await setup();
		await pass();
		writeFileSync(join(clone, "new"), "");
		assert.match(await bash("gh pr create"), /uncommitted/);
		await commit("new");
		assert.match(await bash("gh pr create"), /isn't the one GitHub has/);
		await git(clone, "push", "-q");
		assert.match(await bash("gh pr create"), /haven't passed/);
	});

	test("merging needs the latest main, opening does not", async () => {
		const { bash, github, pass } = await setup();
		await pass();
		await git(github, "update-ref", "refs/heads/main", await git(github, "commit-tree", "-p", "main", "-m", "other", "main^{tree}"));
		assert.equal(await bash("gh pr create"), "allowed");
		assert.match(await bash("gh pr merge 7"), /behind main/);
	});

	test("a command that first changes the code is refused", async () => {
		const { bash, pass } = await setup();
		await pass();
		assert.match(await bash("git commit -am x && gh pr create"), /command of its own/);
		assert.match(await bash("git checkout main && git push"), /command of its own/);
	});

	test("a plain push from main needs a pass", async () => {
		const { bash, clone } = await setup();
		await git(clone, "checkout", "-q", "main");
		assert.match(await bash("git push"), /haven't passed/);
	});

	test("it judges the folder the command runs in", async () => {
		const { bash, clone } = await setup();
		const elsewhere = folder();
		assert.equal(await bash("gh pr create", elsewhere), "allowed");
		assert.match(await bash(`cd ${clone} && gh pr create`, elsewhere), /haven't passed/);
		assert.match(await bash("cd $SOMEWHERE && gh pr create"), /can't be read/);
	});

	test("a hook that breaks blocks the call", async () => {
		assert.equal((await run(HOOK, [], { input: "not JSON, gh pr create" })).status, 2);
	});
});
