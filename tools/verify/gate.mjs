// Decides whether a tool call of Claude's may open or merge a pull request, or push to main: the
// exact code must have passed tools/verify/verify.sh. Reads the call as JSON, as Claude Code hands
// it to a hook, and exits with 2 and a reason to block it.
//
// It recognises commands by their text. That stops mistakes, not every deliberate way around it.
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { basename, resolve } from "node:path";

const REPOSITORY = "LitanyStreak";
const VERIFY = "tools/verify/verify.sh";
const MOVES = /^(am|checkout|cherry-pick|commit|merge|pull|rebase|reset|revert|switch)$/;
const GH_VALUES = /^(-R|--repo|-b|--body|-F|--body-file|-t|--title|--subject|-A|--author-email|--match-head-commit|-H|--head|-B|--base|-l|--label|-a|--assignee|-r|--reviewer|-m|--milestone|-p|--project|-T|--template)$/;

/** Splits a shell command into simple commands, each a list of words without their quotes. */
function commands(source) {
	// The text of a heredoc is not a command
	source = source.replace(/<<-?\s*(['"]?)(\w+)\1([^\n]*)\n[\s\S]*?\n\s*\2(?=\s|\)|$)/g, "$3\n");
	const found = [];
	let words = [], word = null, quoted = false;
	const endWord = () => { if (word !== null) words.push(word); word = null; };
	const endCommand = () => { endWord(); if (words.length) found.push(words); words = []; };
	for (let at = 0; at < source.length; at++) {
		const char = source[at];
		if (char === "\\") {
			at++;
			if (source[at] !== "\n") word = (word ?? "") + (source[at] ?? "");
		} else if (char === "'" && !quoted) {
			const end = source.indexOf("'", at + 1);
			const stop = end === -1 ? source.length : end;
			word = (word ?? "") + source.slice(at + 1, stop);
			at = stop;
		} else if (char === '"') {
			quoted = !quoted;
			word ??= "";
		} else if (quoted && source.startsWith("$(", at)) {
			// Runs before the command that holds it
			let end = at + 2;
			for (let depth = 1; end < source.length; end++) {
				if (source[end] === "(") depth++;
				if (source[end] === ")" && --depth === 0) break;
			}
			found.push(...commands(source.slice(at + 2, end)));
			word += "$";
			at = end;
		} else if (quoted) {
			word += char;
		} else if (char === "#" && word === null) {
			const end = source.indexOf("\n", at);
			at = (end === -1 ? source.length : end) - 1;
		} else if (/[;|&\n()`]/.test(char)) {
			endCommand();
		} else if (/\s/.test(char)) {
			endWord();
		} else {
			word = (word ?? "") + char;
		}
	}
	endCommand();
	return found;
}

const option = (words, ...names) => {
	for (const [at, word] of words.entries()) {
		for (const name of names) {
			if (word === name) return words[at + 1] ?? null;
			if (word.startsWith(name + "=")) return word.slice(name.length + 1);
		}
	}
	return null;
};
const isOurs = (name) => {
	const last = name.replace(/\/$/, "").replace(/\.git$/, "").split(/[/:]/).at(-1);
	return last.toLowerCase() === REPOSITORY.toLowerCase() || last.includes("$");
};
// null is a folder that only the shell knows
const enter = (from, to) => (/[$~*?]/.test(to) || to === "-" ? null : from === null && !to.startsWith("/") ? null : resolve(from ?? "/", to));
const headRef = (head) => (!head || head.includes("$") ? "HEAD" : `refs/heads/${head.split(":").at(-1)}`);
const pullRef = (pull) => {
	const number = /^(?:#|https?:.*\/pull\/)?(\d+)(?:[/?#].*)?$/.exec(String(pull ?? ""))?.[1];
	return number ? `refs/pull/${number}/head` : null;
};

function fromGh(args) {
	const repository = option(args, "-R", "--repo");
	if (repository !== null && !isOurs(repository)) return null;
	const [topic, action, selector] = args.filter((arg, at) => !arg.startsWith("-") && !GH_VALUES.test(args[at - 1] ?? ""));
	if (topic === "api") {
		const text = args.join(" ");
		if (/\b(mergePullRequest|enablePullRequestAutoMerge)\b/.test(text)) return { kind: "merge", ref: null };
		if (/\bcreatePullRequest\b/.test(text)) return { kind: "open", ref: "HEAD" };
		const sends = args.some((arg) => /^(-[fF]|--(field|raw-field|input))/.test(arg));
		const method = (option(args, "-X", "--method") ?? (sends ? "POST" : "GET")).toUpperCase();
		const path = args.map((arg) => /repos\/[^/]+\/([^/]+)\/([^?]+)/.exec(arg)).find(Boolean);
		if (!path || !(isOurs(path[1]) || path[1].includes("{")) || method === "GET") return null;
		if (path[2] === "pulls") return { kind: "open", ref: headRef(args.map((arg) => /^head=(.+)/.exec(arg)?.[1]).find(Boolean)) };
		const pull = /^pulls\/([^/]+)\/merge$/.exec(path[2]);
		if (pull) return { kind: "merge", ref: pullRef(pull[1]) };
		return path[2] === "merges" ? { kind: "merge", ref: null } : null;
	}
	if (topic !== "pr" || args.some((arg) => /^(-h|--help|--disable-auto|--dry-run)$/.test(arg))) return null;
	if (action === "create" || action === "new") return { kind: "open", ref: headRef(option(args, "-H", "--head")) };
	if (action !== "merge") return null;
	if (selector === undefined) return { kind: "merge", ref: "HEAD" };
	const address = /^https?:\/\/[^/]+\/[^/]+\/([^/]+)\/pull\//.exec(selector);
	if (address && !isOurs(address[1])) return null;
	return { kind: "merge", ref: pullRef(selector) ?? (selector.includes("$") ? null : headRef(selector)) };
}

function fromPush(args) {
	const [remote, ...refs] = args.filter((arg, at) => !arg.startsWith("-") && !/^(-o|--push-option)$/.test(args[at - 1] ?? ""));
	if (remote && /[/:]/.test(remote) && !isOurs(remote)) return null;
	if (args.some((arg) => /^--(all|branches|mirror)$/.test(arg))) return { kind: "push", source: "", toMain: true };
	if (args.some((arg) => /^(-n|--dry-run)$/.test(arg))) return null;
	let named = false;
	for (const ref of refs) {
		const [source, target = source] = ref.replace(/^\+/, "").split(":");
		const branch = target.replace(/^refs\/heads\//, "");
		if (branch === "main") return { kind: "push", source, toMain: true };
		named ||= !/^(HEAD|@)$|\$/.test(branch);
	}
	// Unnamed, it is the branch checked out that goes
	return { kind: "push", source: "HEAD", toMain: named || args.includes("--tags") ? false : null };
}

/** Finds what a tool call asks of GitHub that the gate guards. */
function requests(call, cwd) {
	const name = call.tool_name ?? "", input = call.tool_input ?? {};
	if (name !== "Bash") {
		if (typeof input.repo === "string" && !isOurs(input.repo)) return [];
		if (/create_pull_request$/.test(name)) return [{ kind: "open", ref: headRef(input.head), dir: cwd, chained: false }];
		if (/(merge_pull_request|auto_merge)$/.test(name) && input.enabled !== false) {
			const pull = input.pullNumber ?? input.pull_number;
			return [{ kind: "merge", ref: pull === undefined ? "HEAD" : pullRef(pull), dir: cwd, chained: false }];
		}
		return [];
	}
	const found = [];
	let dir = cwd, chained = false;
	for (let words of commands(input.command ?? "")) {
		while (/^(\w+=.*|sudo|env|time|command|exec|nohup|if|then|else|do|while|until|!|\{)$/s.test(words[0] ?? "")) words = words.slice(1);
		const program = basename(words[0] ?? "");
		let args = words.slice(1);
		if (program === "cd" || program === "pushd") {
			dir = enter(dir, args.find((arg) => arg !== "--") ?? "~");
		} else if (/^(ba|z)?sh$/.test(program)) {
			const script = args[args.findIndex((arg) => /^-\w*c$/.test(arg)) + 1];
			if (args.some((arg) => /^-\w*c$/.test(arg)) && script) {
				for (const inner of requests({ tool_name: "Bash", tool_input: { command: script } }, dir ?? cwd)) {
					found.push({ ...inner, dir: dir && inner.dir, chained: chained || inner.chained });
				}
			}
		} else if (program === "git") {
			let gitDir = dir;
			while (args[0]?.startsWith("-")) {
				if (args[0] === "-C") gitDir = enter(gitDir, args[1] ?? "");
				args = args.slice(/^-[Cc]$/.test(args[0]) ? 2 : 1);
			}
			const ask = args[0] === "push" ? fromPush(args.slice(1)) : null;
			if (ask) found.push({ ...ask, dir: gitDir, chained });
			chained ||= MOVES.test(args[0] ?? "");
		} else if (program === "gh") {
			const ask = fromGh(args);
			if (ask) found.push({ ...ask, dir, chained });
			chained ||= args[0] === "pr" && args[1] === "checkout";
		}
	}
	return found;
}

const git = (dir, ...args) =>
	execFileSync("git", args, { cwd: dir, encoding: "utf8", timeout: 30000, stdio: ["ignore", "pipe", "pipe"], env: { ...process.env, GIT_TERMINAL_PROMPT: "0" } }).trim();

/** Tells why a request may not go ahead, or null if it may. */
function refusal(request) {
	const { kind, dir } = request;
	if (dir === null) return "The folder this runs in can't be read from the command. Write its path out, without variables.";
	if (!existsSync(dir)) return `There is no folder ${dir} yet. Create it in a command of its own.`;
	let origin = "";
	try { origin = git(dir, "remote", "get-url", "origin"); } catch { return null; } // not a clone of ours
	if (!isOurs(origin)) return null;

	const branch = git(dir, "branch", "--show-current");
	if (kind === "push" && !(request.toMain ?? branch === "main") && !(request.chained && request.toMain === null)) return null;
	if (request.chained) return `This command changes what is checked out before it gets to GitHub. Do that in a command of its own, run ${VERIFY}, then try again.`;
	if (git(dir, "status", "--porcelain") !== "") return `There are uncommitted changes. Commit them, run ${VERIFY}, then try again.`;

	const commit = git(dir, "rev-parse", "HEAD");
	if (kind === "push") {
		if (!["HEAD", "@", branch].includes(request.source)) return "This pushes something other than the code checked out here to main. Check that code out, then push HEAD:main.";
	} else {
		if (request.ref === null) return "Which pull request this merges can't be read from the command. Use gh pr merge with its number written out.";
		if (request.ref === "HEAD" && branch === "") return "No branch is checked out here. Check out the pull request's branch, then try again.";
		const ref = request.ref === "HEAD" ? `refs/heads/${branch}` : request.ref;
		if (git(dir, "ls-remote", "origin", ref).split("\t")[0] !== commit) return `The commit checked out here isn't the one GitHub has at ${ref}. Check out that branch and push or pull, in a command of its own, then try again.`;
	}
	if (kind !== "open") {
		git(dir, "fetch", "--quiet", "origin", "refs/heads/main");
		if (git(dir, "rev-list", "-n", "1", "HEAD..FETCH_HEAD") !== "") return `This branch is behind main. Bring it up to date with origin/main, run ${VERIFY}, then try again.`;
	}
	const passes = resolve(dir, git(dir, "rev-parse", "--git-common-dir"), "litany-passes");
	return existsSync(resolve(passes, git(dir, "rev-parse", "HEAD^{tree}"))) ? null : `The checks haven't passed on this exact code. Run ${VERIFY}, then try again.`;
}

const call = JSON.parse(readFileSync(0, "utf8"));
for (const request of requests(call, call.cwd ?? process.cwd())) {
	const reason = refusal(request);
	if (reason !== null) {
		console.error(reason);
		process.exit(2);
	}
}
