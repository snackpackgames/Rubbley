#!/usr/bin/env bash
# Stop hook: the fast part of scripts/check.sh, run on what this branch changed.
#
# When Claude tries to end its turn, this runs the GDScript formatter check and
# lint on every .gd file changed since the branch left main (committed or not),
# and the skills-mirror check if a skill changed. On a failure it exits 2:
# Claude Code then sends stderr back to Claude, which keeps working until the
# gates pass. Claude Code stops honouring the block after eight in a row.
#
# It skips Godot's compile step and the whole-project gates, which take about
# a minute; scripts/check.sh still runs those before a commit and in CI. If
# the pinned formatter isn't downloaded yet it skips the formatter rather than
# fetch it here.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root" || exit 0
cat >/dev/null # hook input; not needed

base="$(git merge-base HEAD origin/main 2>/dev/null || git rev-parse HEAD 2>/dev/null)" || exit 0
changed="$(
	{
		git diff --name-only --diff-filter=ACMR "$base" --
		git ls-files --others --exclude-standard
	} | sort -u
)"
[ -n "$changed" ] || exit 0

failed=()

if grep -qE '^\.(claude|agents)/skills/' <<<"$changed"; then
	scripts/sync-skills.sh --check >&2 || failed+=("skills mirror (run scripts/sync-skills.sh)")
fi

scripts=()
while IFS= read -r file; do
	case "$file" in
		addons/* | unity/* | prototypes/* | .claude/* | .agents/*) ;;
		*.gd) [ -f "$file" ] && scripts+=("$file") ;;
	esac
done <<<"$changed"

if [ "${#scripts[@]}" -gt 0 ]; then
	# shellcheck source=scripts/lib.sh
	source scripts/lib.sh
	version="$(rubbley_read_pin .gdscript-formatter-version 2>/dev/null)" || version=""
	name="gdscript-formatter-${version}-$(rubbley_os)-$(rubbley_arch)"
	[ "$(rubbley_os)" = "windows" ] && name+=".exe"
	formatter=".tools/gdscript-formatter/$version/$name"
	if [ -n "$version" ] && [ -x "$formatter" ]; then
		"$formatter" --check --reorder-code "${scripts[@]}" >&2 ||
			failed+=("format (run scripts/check.sh --fix to apply it)")
		"$formatter" lint "${scripts[@]}" >&2 || failed+=("lint")
	fi
fi

if [ "${#failed[@]}" -gt 0 ]; then
	echo "Not done yet: these gates fail on files this branch changed: ${failed[*]}." >&2
	echo "Fix them, then finish. scripts/check.sh runs the full gate." >&2
	exit 2
fi
exit 0
