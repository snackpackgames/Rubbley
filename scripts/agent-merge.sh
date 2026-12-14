#!/usr/bin/env bash
# Ported from snackpackgames/fiber scripts/agent-merge.sh @ eebaca52. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
# The deterministic half of agent-merge: picks the batch of `merge:low-risk` PRs to merge, and
# checks and comments around the push. No model involved, and it never runs PR code. The
# workflow merges the batch onto main, tests the result, and pushes exactly that commit.
# Policy: docs/agents/pr-triage-routine-prompt.md#merging
#
# Usage:
#   bash scripts/agent-merge.sh --check <pr>            # one PR's verdict: OK, SOLO (test alone) or SKIP
#   bash scripts/agent-merge.sh --select <out>          # write the batch, "<pr> <sha>" per line
#   bash scripts/agent-merge.sh --verify <batch> <base> # fail unless main and every PR head are unchanged
#   bash scripts/agent-merge.sh --comment <batch> merged|failed
#
# Batch files hold one "<pr> <head-sha>" pair per line, oldest PR first.
#
# Env: GH_TOKEN (or gh auth), GITHUB_REPOSITORY (default snackpackgames/Rubbley),
#      TRIAGE_ACTOR (optional status-creator login), AGENT_MERGE_MAX (batch size, default 5).
set -euo pipefail

REPO="${GITHUB_REPOSITORY:-snackpackgames/Rubbley}"
TRIAGE_ACTOR="${TRIAGE_ACTOR:-}"
MAX_MERGES="${AGENT_MERGE_MAX:-5}"
LOW_RISK="merge:low-risk"
HIGH_RISK="merge:high-risk"
# Comment markers, each followed by " sha=<head>". A PR in a multi-PR batch that failed its
# tests is a suspect: it's retried in a batch of its own. One that fails on its own is blocked.
SUSPECT_MARKER="<!-- agent-merge batch-suspect"
BLOCKED_MARKER="<!-- agent-merge batch-failed"

usage() {
	# The comment block at the top of this file, without the shebang.
	awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0" >&2
	exit 2
}

# Prints "OK" or "SKIP <reason>" for one PR. Any API failure is a SKIP (fail closed).
evaluate() {
	local number="$1" pr sha state draft base labels
	# Joined with "|" because tab is IFS whitespace: an empty labels field would
	# collapse and shift every field after it. "|" can't appear in the other fields.
	pr=$(gh api "repos/$REPO/pulls/$number" \
		--jq '[.head.sha, .state, (.draft|tostring), .base.ref, ([.labels[].name]|join(","))] | join("|")') \
		|| { echo "SKIP could not read PR"; return; }
	IFS='|' read -r sha state draft base labels <<<"$pr"

	[[ "$state" == "open" ]] || { echo "SKIP state=$state"; return; }
	[[ "$draft" == "false" ]] || { echo "SKIP draft"; return; }
	[[ "$base" == "main" ]] || { echo "SKIP base=$base"; return; }
	[[ ",$labels," == *",$LOW_RISK,"* ]] || { echo "SKIP no $LOW_RISK label"; return; }
	[[ ",$labels," != *",$HIGH_RISK,"* ]] || { echo "SKIP has $HIGH_RISK label"; return; }

	# Re-run hard rules H1-H12 (CI, mergeability, reviews, paths, size, tests...) on the
	# current head, so a mistaken label can't merge a PR the rules would stop.
	local rules rule_pr rule rule_sha rule_reason
	rules=$(python3 "$(dirname "${BASH_SOURCE[0]}")/pr_triage_rules.py" "$number") \
		|| { echo "SKIP hard-rule script failed"; return; }
	read -r rule_pr rule rule_sha rule_reason <<<"$rules"
	[[ "$rule" == "PASS" ]] || { echo "SKIP rules returned $rule: $rule_reason"; return; }
	[[ "$rule_sha" == "$sha" ]] || { echo "SKIP head moved while checking ($rule_sha)"; return; }

	local files
	files=$(gh api "repos/$REPO/pulls/$number/files?per_page=100" --paginate --jq '.[].filename') \
		|| { echo "SKIP could not read files"; return; }

	# Stand-in for a merge queue: main must not have touched any file this PR touches
	# since the PR branched. The compare API lists at most 300 files; past that, skip:
	# a branch that far behind also has CI results from a stale base and should be updated.
	local main_files main_count overlap
	main_files=$(gh api "repos/$REPO/compare/$sha...main" --jq '.files[].filename') \
		|| { echo "SKIP could not compare with main"; return; }
	main_count=$(grep -c . <<<"$main_files" || true)
	[[ "$main_count" -lt 300 ]] || { echo "SKIP branch is far behind main (300+ files changed there); update the branch"; return; }
	overlap=$(grep -Fxf <(printf '%s\n' "$files") <<<"$main_files" | head -3 | paste -sd, - || true)
	[[ -z "$overlap" ]] || { echo "SKIP main also changed: $overlap"; return; }

	# The triage verdict must be on THIS head SHA. Statuses list newest first.
	local triage triage_state triage_creator
	triage=$(gh api "repos/$REPO/commits/$sha/statuses?per_page=100" \
		--jq '[.[] | select(.context == "pr-triage")][0] | "\(.state)|\(.creator.login)"') \
		|| { echo "SKIP could not read statuses"; return; }
	IFS='|' read -r triage_state triage_creator <<<"$triage"
	[[ "$triage_state" == "success" ]] || { echo "SKIP no pr-triage success on $sha"; return; }
	if [[ -n "$TRIAGE_ACTOR" && "$triage_creator" != "$TRIAGE_ACTOR" ]]; then
		echo "SKIP pr-triage status by $triage_creator, expected $TRIAGE_ACTOR"; return
	fi

	# This exact head failed the tests in a batch of its own. Wait for a new push or a person,
	# rather than failing the same tests every day.
	local markers
	markers=$(gh api "repos/$REPO/issues/$number/comments?per_page=100" --paginate \
		--jq ".[] | .body | select(startswith(\"$BLOCKED_MARKER sha=$sha\") or startswith(\"$SUSPECT_MARKER sha=$sha\")) | split(\" \")[2]") \
		|| { echo "SKIP could not read comments"; return; }
	[[ "$markers" != *batch-failed* ]] || { echo "SKIP $sha failed the tests on its own"; return; }
	# This head was in a multi-PR batch that failed: it may not be at fault, so test it alone.
	[[ "$markers" != *batch-suspect* ]] || { echo "SOLO $sha"; return; }

	echo "OK $sha"
}

# Files the PR changes, one per line.
pr_files() {
	gh api "repos/$REPO/pulls/$1/files?per_page=100" --paginate --jq '.[].filename'
}

run_url="${GITHUB_SERVER_URL:-https://github.com}/$REPO/actions/runs/${GITHUB_RUN_ID:-local}"

case "${1:-}" in
--check)
	[[ -n "${2:-}" ]] || usage
	echo "#$2: $(evaluate "$2")"
	;;

--select)
	[[ -n "${2:-}" ]] || usage
	out="$2"
	: >"$out"
	echo "agent-merge: selecting from $REPO, max=$MAX_MERGES"
	candidates=$(gh api "repos/$REPO/issues?state=open&labels=$LOW_RISK&per_page=100" --paginate \
		--jq '.[] | select(.pull_request) | .number' | sort -n)
	[[ -n "$candidates" ]] || { echo "no $LOW_RISK PRs"; exit 0; }
	# Nothing is merged until the whole batch passes, so the overlap check against main can't
	# see the other PRs in the batch: also require that no two PRs in it share a file.
	batch_files=""
	selected=0
	for number in $candidates; do
		if (( selected >= MAX_MERGES )); then
			echo "#$number: SKIP batch already has $MAX_MERGES PRs"
			continue
		fi
		verdict=$(evaluate "$number")
		if [[ "$verdict" == SOLO* ]]; then
			if (( selected > 0 )); then
				echo "#$number: SKIP suspect from a failed batch; waits for a batch of its own"
				continue
			fi
			echo "#$number: suspect from a failed batch; testing it on its own"
			echo "$number ${verdict#SOLO }" >>"$out"
			selected=1
			break
		fi
		if [[ "$verdict" == OK* ]]; then
			files=$(pr_files "$number") || { echo "#$number: SKIP could not read files"; continue; }
			shared=$(grep -Fxf <(printf '%s\n' "$files") <<<"$batch_files" | head -3 | paste -sd, - || true)
			[[ -z "$shared" ]] || verdict="SKIP shares files with an earlier PR in this batch: $shared"
		fi
		echo "#$number: $verdict"
		[[ "$verdict" == OK* ]] || continue
		echo "$number ${verdict#OK }" >>"$out"
		batch_files+="$files"$'\n'
		selected=$((selected + 1))
	done
	echo "agent-merge: selected $selected"
	;;

--verify)
	[[ -n "${2:-}" && -n "${3:-}" ]] || usage
	batch="$2" base_sha="$3"
	main_sha=$(gh api "repos/$REPO/commits/main" --jq .sha)
	[[ "$main_sha" == "$base_sha" ]] || { echo "main moved during the run ($base_sha -> $main_sha); merging nothing"; exit 1; }
	while read -r number sha; do
		current=$(gh api "repos/$REPO/pulls/$number" --jq '"\(.state) \(.head.sha)"')
		[[ "$current" == "open $sha" ]] || { echo "#$number changed during the run ($current); merging nothing"; exit 1; }
	done <"$batch"
	echo "main and all $(grep -c . "$batch") PR heads unchanged"
	;;

--comment)
	[[ -n "${2:-}" && ( "${3:-}" == merged || "${3:-}" == failed ) ]] || usage
	batch="$2" outcome="$3"
	numbers=$(cut -d' ' -f1 "$batch" | sed 's/^/#/' | paste -sd' ' -)
	size=$(grep -c . "$batch")
	while read -r number sha; do
		if [[ "$outcome" == merged ]]; then
			body="Merged by \`agent-merge\` at \`${sha:0:7}\` in a batch with $numbers. The batch was merged onto \`main\` and passed the full test suite as one commit before it was pushed. [Run]($run_url)"
		elif (( size > 1 )); then
			body="$SUSPECT_MARKER sha=$sha -->
**agent-merge:** the batch $numbers, merged onto \`main\` together, failed the test suite, so nothing was merged. Any one of them may be at fault, so each is retried in a batch of its own on a later run. [Run]($run_url)"
		else
			body="$BLOCKED_MARKER sha=$sha -->
**agent-merge:** this PR, merged onto \`main\` on its own, failed the test suite, so it wasn't merged. It won't be retried at \`${sha:0:7}\`: push a fix, or merge it by hand if the failure is unrelated. [Run]($run_url)"
		fi
		gh api "repos/$REPO/issues/$number/comments" -f body="$body" >/dev/null \
			|| echo "#$number: comment failed"
	done <"$batch"
	;;

*)
	usage
	;;
esac
