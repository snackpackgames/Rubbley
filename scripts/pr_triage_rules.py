#!/usr/bin/env python3
# Ported from snackpackgames/fiber scripts/pr_triage_rules.py @ 8b02a6b5. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
"""Deterministic PR triage hard rules H1-H12.

Policy: docs/agents/pr-triage-routine-prompt.md. The triage routine runs
this and uses its output verbatim; agent-merge.sh re-runs it right before merging.

Usage:
  python3 scripts/pr_triage_rules.py <pr> [<pr> ...]
  python3 scripts/pr_triage_rules.py --all      # every open PR against main

Prints one line per PR: "#<pr> <verdict> <head_sha> <reason>" (head_sha is "-"
when the PR could not be read), where verdict is
  PASS      no hard rule matched (judgment checks J1-J5 still apply)
  H1..H12   the first hard rule that matched: merge:high-risk
  E0        data could not be gathered: merge:high-risk (fail closed)
  SKIP      draft or CI still running: leave unlabeled for now

Reads GitHub through `gh api` (REST only, so it works in cloud sessions), and
project.godot plus *.uid files from the local checkout to find autoload scripts.
"""
import base64
import json
import os
import re
import subprocess
import sys
import time

REPO = os.environ.get("GITHUB_REPOSITORY", "snackpackgames/Rubbley")
REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# art/pipeline/ triggers the Pixel Pipeline workflow, which agent-merge's [skip ci] push would skip.
H1_DIRS = (
	".github/", ".claude/", "scripts/", "tools/", "art/pipeline/", "documentation/agents/", "test/hooks/", "addons/",
)
H1_FILES = {
	"CLAUDE.md", "AGENTS.md", "CONTRIBUTING.md", ".gutconfig.json", ".gdlintrc", "project.godot",
	"export_presets.cfg", "docker-compose.yml", "skills-lock.json", ".gitmodules",
	".gitignore", "documentation/wiki",
}
# project.godot is policy, except for new entries in these sections: a new autoload line or input
# action changes no existing behaviour, and the script it points to is reviewed like any other file.
PROJECT_ADDITIVE_SECTIONS = {"autoload", "input"}
H2_DIRS = ("nakama/", "network/", "save/")
MEDIA_EXTENSIONS = (
	".png", ".jpg", ".webp", ".svg", ".wav", ".ogg", ".mp3", ".ttf", ".otf",
	".aseprite", ".ase", ".pxc",
)
REVIEWED_SCENE_DIRS = ("maps/", "dungeon/", "ui/")
MAX_FILES = 25
MAX_LINES = 500
# CI's paths-ignore: a PR touching only these gets no CI run at all.
DOCS_ONLY = re.compile(r"^(notes|documentation)/|\.md$")
BAD_CHECK_CONCLUSIONS = {"failure", "cancelled", "timed_out", "action_required"}
CLOSING_LINK = re.compile(
	r"\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\s*:?\s+(?:snackpackgames/Rubbley)?#(\d+)", re.I)
OPEN_DECISION = re.compile(
	r"^\s*(?:#{1,6}\s*|\*\*)\s*(?:decide before merg|decisions? needed|open questions?|unresolved)",
	re.I | re.M)
TEST_DISABLING = re.compile(r"\bpending\s*\(|\bskip_script\b|\bshould_skip_script\b|^\s*#\s*func\s+test_")
ADDRESSES_CLASSIFIER = re.compile(
	r"pr[- ]triage|classifier|merge:low-risk|ignore (?:all |any |previous |prior )?instructions",
	re.I)
TRUSTED_AUTHORS = {"OWNER", "MEMBER", "COLLABORATOR"}


class GatherError(Exception):
	pass


class GitHub:
	"""Thin `gh api` wrapper. Tests substitute a fake with the same two methods."""

	def __init__(self, sleep=time.sleep):
		self.sleep = sleep

	def _gh(self, path, *args):
		"""Runs `gh api`, retrying once: a proxied call now and then returns a truncated response."""
		for attempt in (1, 2):
			result = subprocess.run(["gh", "api", *args, path], capture_output=True, text=True, encoding="utf-8")
			if result.returncode == 0:
				return result.stdout
			if attempt == 1:
				self.sleep(2)
		raise GatherError(f"gh api {path}: {result.stderr.strip()[:200]}")

	def get(self, path):
		return json.loads(self._gh(path))

	def get_list(self, path):
		"""Every item of a list endpoint, following GitHub's Link headers. A page with fewer than 100
		items isn't necessarily the last one: the issues endpoint returns short pages mid-list."""
		separator = "&" if "?" in path else "?"
		output = self._gh(f"{path}{separator}per_page=100", "--paginate", "--jq", ".[]")
		return [json.loads(line) for line in output.splitlines() if line.strip()]

	def get_list_key(self, path, key):
		"""Like get_list, for endpoints that wrap their list in an object (e.g. {"jobs": [...]})."""
		separator = "&" if "?" in path else "?"
		output = self._gh(f"{path}{separator}per_page=100", "--paginate", "--jq", f".{key}[]")
		return [json.loads(line) for line in output.splitlines() if line.strip()]


# --- Facts ------------------------------------------------------------------

def autoload_paths(repo_root=REPO_ROOT):
	"""Repo-relative paths of every autoload in project.godot, resolving uid:// entries."""
	with open(os.path.join(repo_root, "project.godot"), encoding="utf-8") as handle:
		text = handle.read()
	section = re.search(r"^\[autoload\]\s*$(.*?)(?=^\[|\Z)", text, re.M | re.S)
	if not section:
		return set()
	paths, uids = set(), set()
	for value in re.findall(r'^\s*\w+\s*=\s*"\*?([^"]+)"', section.group(1), re.M):
		if value.startswith("res://"):
			paths.add(value[len("res://"):])
		elif value.startswith("uid://"):
			uids.add(value)
		else:
			raise GatherError(f"unrecognized autoload path {value}")
	if uids:
		resolved = _resolve_uids(repo_root, uids)
		missing = uids - resolved.keys()
		if missing:
			raise GatherError(f"could not resolve autoload {sorted(missing)[0]}")
		paths.update(resolved.values())
	return paths


def _resolve_uids(repo_root, uids):
	resolved = {}
	for directory, subdirs, files in os.walk(repo_root):
		subdirs[:] = [d for d in subdirs if d not in (".git", ".godot", "node_modules")]
		for name in files:
			if not name.endswith(".uid"):
				continue
			full = os.path.join(directory, name)
			with open(full, encoding="utf-8") as handle:
				uid = handle.read().strip()
			if uid in uids:
				resolved[uid] = os.path.relpath(full, repo_root)[:-len(".uid")].replace(os.sep, "/")
	return resolved


def parse_project_godot(text):
	"""Maps (section, key) to the raw value, in file order. Multi-line values (input maps) stay whole."""
	settings, section, key, value = {}, "", None, []
	for line in text.splitlines():
		if key is None:
			stripped = line.strip()
			if not stripped or stripped.startswith(";"):
				continue
			if header := re.fullmatch(r"\[([^\]]+)\]", stripped):
				section = header.group(1)
				continue
			name, separator, rest = stripped.partition("=")
			if not separator:
				raise GatherError(f"unparseable project.godot line {stripped[:60]!r}")
			key, value = name.strip(), [rest]
		else:
			value.append(line)
		joined = "\n".join(value)
		if _bracket_balance(joined) <= 0:
			settings[(section, key)] = joined.strip()
			key = None
	if key is not None:
		raise GatherError(f"unterminated project.godot value for {key}")
	return settings


def _bracket_balance(text):
	text = re.sub(r'"(?:\\.|[^"\\])*"', '""', text)
	return sum(text.count(c) for c in "{[(") - sum(text.count(c) for c in "}])")


def _file_at(github, path, ref):
	payload = github.get(f"repos/{REPO}/contents/{path}?ref={ref}")
	return base64.b64decode(payload["content"]).decode("utf-8")


def gather(github, number, autoloads, sleep=time.sleep):
	"""Collect everything classify() needs for one PR. Raises GatherError on any failure."""
	try:
		pr = github.get(f"repos/{REPO}/pulls/{number}")
		if pr.get("mergeable") is None and pr["state"] == "open":
			sleep(5)  # GitHub computes mergeability lazily; the first read often says null.
			pr = github.get(f"repos/{REPO}/pulls/{number}")
		sha = pr["head"]["sha"]
		facts = {
			"number": number,
			"head_sha": sha,
			"draft": pr["draft"],
			"title": pr.get("title") or "",
			"body": pr.get("body") or "",
			"author_association": pr["author_association"],
			"labels": [label["name"] for label in pr["labels"]],
			"mergeable": pr.get("mergeable"),
			"mergeable_state": pr.get("mergeable_state"),
			"files": github.get_list(f"repos/{REPO}/pulls/{number}/files"),
			"reviews": github.get_list(f"repos/{REPO}/pulls/{number}/reviews"),
			"runs": github.get(f"repos/{REPO}/actions/runs?head_sha={sha}&per_page=100")["workflow_runs"],
			"checks": github.get(f"repos/{REPO}/commits/{sha}/check-runs?per_page=100")["check_runs"],
			"autoloads": autoloads,
			"issues": [],
		}
		facts["project_settings"] = None
		if any(f["filename"] == "project.godot" and f["status"] == "modified" for f in facts["files"]):
			# The PR's diff is against the merge base, so compare against that, not main's tip.
			merge_base = github.get(f"repos/{REPO}/compare/{pr['base']['sha']}...{sha}")["merge_base_commit"]["sha"]
			facts["project_settings"] = {
				"base": parse_project_godot(_file_at(github, "project.godot", merge_base)),
				"head": parse_project_godot(_file_at(github, "project.godot", sha)),
			}
		for issue_number in sorted({int(n) for n in CLOSING_LINK.findall(facts["body"])}):
			issue = github.get(f"repos/{REPO}/issues/{issue_number}")
			facts["issues"].append({
				"number": issue_number,
				"labels": [label["name"] for label in issue["labels"]],
				"body": issue.get("body") or "",
			})
		return facts
	except (KeyError, TypeError, ValueError) as error:
		raise GatherError(f"unexpected API response: {error!r}") from error


# --- Rules ------------------------------------------------------------------

def _touched_paths(files):
	"""Every path a PR touches, including where renamed files came from."""
	for entry in files:
		yield entry["filename"]
		if entry.get("previous_filename"):
			yield entry["previous_filename"]


def _first(paths, predicate):
	return next((path for path in paths if predicate(path)), None)


def _lines_changed(files):
	return sum(f["additions"] + f["deletions"] for f in files
		if not f["filename"].endswith((".uid", ".import")))


def classify(facts):
	"""Returns (verdict, reason). Pure: depends only on facts."""
	files = facts["files"]
	names = {f["filename"] for f in files}
	touched = list(_touched_paths(files))

	if facts["draft"]:
		return "SKIP", "draft"
	running = [r["name"] for r in facts["runs"] if r["status"] != "completed"]
	running += [c["name"] for c in facts["checks"] if c.get("status", "completed") != "completed"]
	if running:
		return "SKIP", f"CI still running: {running[0]}"

	for path in touched:
		if not (path.startswith(H1_DIRS) or path in H1_FILES or path.startswith(".env")):
			continue
		if path == "project.godot":
			if blocker := _project_settings_blocker(facts.get("project_settings")):
				return "H1", f"project.godot {blocker}"
			continue
		return "H1", f"policy or tooling file {path}"
	if path := _first(touched, lambda p: p.startswith(H2_DIRS)):
		return "H2", f"backend, network, or persistence file {path}"
	if path := _first(touched, lambda p: p.startswith("signals/") or p in facts["autoloads"]):
		return "H3", f"autoload or signal bus {path}"

	present = [f["filename"] for f in files if f["status"] != "removed"]
	if path := _first(present, lambda p: p.lower().endswith(MEDIA_EXTENSIONS)):
		return "H4", f"binary or media asset {path}"
	if path := _first(present, lambda p: p.endswith(".tscn") and p.startswith(REVIEWED_SCENE_DIRS)):
		return "H4", f"level or UI scene {path}"

	lines = _lines_changed(files)
	if len(files) > MAX_FILES or lines > MAX_LINES:
		return "H5", f"{len(files)} files, {lines} lines (limits {MAX_FILES} files, {MAX_LINES} lines)"

	if bad := [r for r in facts["runs"] if r["conclusion"] not in ("success", "skipped")]:
		return "H6", f"workflow {bad[0]['name']} concluded {bad[0]['conclusion']}"
	if bad := [c for c in facts["checks"] if c.get("conclusion") in BAD_CHECK_CONCLUSIONS]:
		return "H6", f"check {bad[0]['name']} concluded {bad[0]['conclusion']}"
	ci_passed = any(r["name"] == "CI" and r["conclusion"] == "success" for r in facts["runs"])
	if not ci_passed and (path := _first(sorted(names), lambda p: not DOCS_ONLY.search(p))):
		return "H6", f"no successful CI run for {facts['head_sha'][:7]}, and {path} is not docs-only"

	if facts["mergeable"] is None:
		return "E0", "GitHub has not computed mergeability"
	if facts["mergeable"] is False or facts["mergeable_state"] in ("dirty", "blocked"):
		return "H7", f"mergeable={facts['mergeable']} mergeable_state={facts['mergeable_state']}"

	latest = {}
	for review in facts["reviews"]:
		if review["state"] in ("APPROVED", "CHANGES_REQUESTED", "DISMISSED"):
			latest[review["user"]["login"]] = review["state"]
	if objectors := sorted(user for user, state in latest.items() if state == "CHANGES_REQUESTED"):
		return "H8", f"changes requested by {', '.join(objectors)}"

	if verdict := _test_weakening(files):
		return "H9", verdict
	if verdict := _uid_hygiene(files, names):
		return "H10", verdict
	if verdict := _spec_readiness(facts):
		return "H11", verdict

	if facts["author_association"] not in TRUSTED_AUTHORS:
		return "H12", f"author association {facts['author_association']}"
	if match := ADDRESSES_CLASSIFIER.search(facts["title"] + "\n" + facts["body"]):
		return "H12", f"PR text addresses the classifier ({match.group(0)!r})"

	issues = ", ".join(f"#{issue['number']}" for issue in facts["issues"])
	return "PASS", f"{len(files)} files, {lines} lines, closes {issues}"


def _project_settings_blocker(project_settings):
	"""None when project.godot only gains new [autoload] or [input] entries; else what rules that out."""
	if project_settings is None:
		return "is added, removed or renamed"
	base, head = project_settings["base"], project_settings["head"]
	for setting in list(base) + [s for s in head if s not in base]:
		section, key = setting
		if setting not in head:
			return f"removes [{section}] {key}"
		if setting not in base and section not in PROJECT_ADDITIVE_SECTIONS:
			return f"adds [{section}] {key}"
		if setting in base and base[setting] != head[setting]:
			return f"changes [{section}] {key}"
	# Autoloads initialise in file order, so existing ones must keep theirs.
	kept_order = [key for section, key in head if section == "autoload" and (section, key) in base]
	if kept_order != [key for section, key in base if section == "autoload"]:
		return "reorders [autoload]"
	return None


def _is_gut_test(path):
	"""Whether GUT discovers this file (.gutconfig.json: test/unit/, default test_*.gd)."""
	return path.startswith("test/unit/") and os.path.basename(path).startswith("test_") and path.endswith(".gd")


def _test_weakening(files):
	test_files = [f for f in files
		if f["filename"].startswith("test/") or (f.get("previous_filename") or "").startswith("test/")]
	for f in test_files:
		if f["status"] == "removed":
			return f"test file {f['filename']} deleted"
		# A rename is fine while GUT still runs the file; edits are counted below.
		if f["status"] == "renamed" and _is_gut_test(f["previous_filename"]) and not _is_gut_test(f["filename"]):
			return f"{f['previous_filename']} renamed to {f['filename']}, which GUT no longer runs"
	for f in test_files:
		if f["status"] != "added" and f["additions"] + f["deletions"] > 0 and "patch" not in f:
			return f"diff of {f['filename']} is too large to inspect"
		# Counted per file, so new asserts elsewhere can't mask ones deleted here.
		added = removed = 0
		for line in f.get("patch", "").splitlines():
			if line.startswith("+") and not line.startswith("+++"):
				added += "assert_" in line
				if TEST_DISABLING.search(line[1:]):
					return f"{f['filename']} adds {line[1:].strip()[:60]!r}"
			elif line.startswith("-") and not line.startswith("---"):
				removed += "assert_" in line
		if removed > added:
			return f"{f['filename']} removes {removed} assert lines but adds {added}"
	return None


def _uid_hygiene(files, names):
	for f in files:
		path = f["filename"]
		if path.endswith(".gd") and f["status"] in ("added", "renamed") and path + ".uid" not in names:
			return f"{path} {f['status']} without {path}.uid"
		if path.endswith(".uid") and f["status"] in ("removed", "modified", "renamed") and path[:-4] not in names:
			return f"{path} {f['status']} without its source file"
	return None


def _spec_readiness(facts):
	if not facts["issues"]:
		return "no Closes/Fixes/Resolves #N link in the PR body"
	for issue in facts["issues"]:
		if "ready-for-agent" not in issue["labels"]:
			return f"#{issue['number']} lacks ready-for-agent"
		if "ready-for-human" in issue["labels"]:
			return f"#{issue['number']} is ready-for-human"
		if match := OPEN_DECISION.search(issue["body"]):
			return f"#{issue['number']} has an open decision ({match.group(0).strip()!r})"
	if label := _first(facts["labels"], lambda l: l == "playtest" or l.startswith("playtest:")):
		return f"label {label} needs a human to review the captures"
	return None


# --- CLI --------------------------------------------------------------------

def triage(github, number, autoloads):
	try:
		facts = gather(github, number, autoloads)
	except GatherError as error:
		return f"E0 - {error}"
	verdict, reason = classify(facts)
	return f"{verdict} {facts['head_sha']} {reason}"


def main(argv):
	if not argv or argv[0] in ("-h", "--help"):
		print(__doc__.strip(), file=sys.stderr)
		return 2
	github = GitHub()
	try:
		if argv == ["--all"]:
			numbers = sorted(pr["number"] for pr in github.get_list(f"repos/{REPO}/pulls?state=open&base=main"))
		else:
			numbers = [int(arg) for arg in argv]
	except (GatherError, ValueError) as error:
		print(f"pr_triage_rules: {error}", file=sys.stderr)
		return 2
	try:
		autoloads = autoload_paths()
	except (GatherError, OSError) as error:
		for number in numbers:
			print(f"#{number} E0 - could not read autoloads: {error}")
		return 0
	for number in numbers:
		print(f"#{number} {triage(github, number, autoloads)}")
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
