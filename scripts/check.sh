#!/usr/bin/env bash
# Runs every repo quality gate: the GDScript gates (ADR 0014) and the skills
# mirror. Agents run it before every commit, and CI runs it in the required
# PR check.
#
#   scripts/check.sh        # check everything
#   scripts/check.sh --fix  # sync the skills mirror and apply the formatter
#
# Gates: first, .agents/skills/ must mirror .claude/skills/ exactly
# (scripts/sync-skills.sh). Then Godot's --check-only with warnings as errors,
# then the GDQuest formatter (pinned in .gdscript-formatter-version) and its
# lint, which runs every rule: none contradicts the official style guide at
# 0.27.0. Every .gd in the Godot project is checked except vendored addons/.
# Last, every skipped test must be quarantined against an open issue, looked
# up with gh. Exits non-zero if any gate fails.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root" || exit 1

fix=false
case "${1:-}" in
	"") ;;
	--fix) fix=true ;;
	*)
		echo "Usage: scripts/check.sh [--fix]" >&2
		exit 2
		;;
esac

failed=()

# --- Skills mirror -----------------------------------------------------------

if $fix; then
	echo "== Skills mirror (sync)" >&2
	"$root/scripts/sync-skills.sh" || failed+=("skills mirror")
else
	echo "== Skills mirror" >&2
	"$root/scripts/sync-skills.sh" --check || failed+=("skills mirror")
fi

# --- Godot -------------------------------------------------------------------

# env.sh also sources scripts/lib.sh.
# shellcheck source=scripts/env.sh
source "$root/scripts/env.sh"
if [ -z "${GODOT_BIN:-}" ]; then
	exit 1
fi

echo "== Import" >&2
"$GODOT_BIN" --headless --path "$root" --import >/dev/null || failed+=("import")

# unity/ and prototypes/ hold other projects; addons/ is vendored code.
scripts=()
while IFS= read -r script; do
	scripts+=("$script")
done < <(
	find . \( -path ./addons -o -path ./unity -o -path ./prototypes -o -path ./.godot \
		-o -path ./.tools -o -path ./.git -o -path ./.claude -o -path ./.agents \) -prune \
		-o -type f -name "*.gd" -print | sed 's|^\./||' | sort
)
if [ "${#scripts[@]}" -eq 0 ]; then
	echo "No .gd files found" >&2
	exit 1
fi

echo "== Compile (${#scripts[@]} scripts)" >&2
compile_failed=false
for script in "${scripts[@]}"; do
	if ! "$GODOT_BIN" --headless --path "$root" --check-only --script "res://$script" >/dev/null; then
		echo "Compile failed: $script" >&2
		compile_failed=true
	fi
done
$compile_failed && failed+=("compile")

# --- Formatter ---------------------------------------------------------------

formatter_version="$(rubbley_read_pin "$root/.gdscript-formatter-version")" || exit 1
formatter_dir="$root/.tools/gdscript-formatter/$formatter_version"

# Release assets are named by rubbley_os and rubbley_arch, plus .exe on Windows.
os="$(rubbley_os)"
formatter_name="gdscript-formatter-${formatter_version}-${os}-$(rubbley_arch)"
[ "$os" = "windows" ] && formatter_name+=".exe"
formatter="$formatter_dir/$formatter_name"

if [ ! -x "$formatter" ]; then
	rubbley_fetch_zip \
		"https://github.com/GDQuest/GDScript-formatter/releases/download/${formatter_version}/${formatter_name}.zip" \
		"$formatter_dir" &&
		chmod +x "$formatter"
fi
if ! "$formatter" --version 2>/dev/null | grep -qx "gdscript-formatter ${formatter_version}"; then
	echo "No GDScript formatter ${formatter_version} at $formatter" >&2
	exit 1
fi

if $fix; then
	echo "== Format (fix)" >&2
	"$formatter" --reorder-code "${scripts[@]}" || failed+=("format")
else
	echo "== Format" >&2
	"$formatter" --check --reorder-code "${scripts[@]}" || failed+=("format")
fi

echo "== Lint" >&2
"$formatter" lint "${scripts[@]}" || failed+=("lint")

# --- Global RNG --------------------------------------------------------------

# Gameplay code under game/ must draw randomness from a passed-in
# RandomNumberGenerator (ADR 0018, ADR 0014), never global RNG or unseeded
# Array helpers.
game_scripts=()
for script in "${scripts[@]}"; do
	case "$script" in game/*) game_scripts+=("$script") ;; esac
done

echo "== Global RNG" >&2
if [ "${#game_scripts[@]}" -gt 0 ]; then
	rng_hits="$(awk '
		{
			line = $0
			sub(/#.*/, "", line)
			if (line ~ /(^|[^.A-Za-z0-9_])(randf|randi|randfn|randf_range|randi_range|randomize|seed|rand_from_seed)[[:space:]]*\(/ \
				|| line ~ /\.(shuffle|pick_random|randomize)[[:space:]]*\(/) {
				print FILENAME ":" FNR ": " $0
			}
		}
	' "${game_scripts[@]}")"
	if [ -n "$rng_hits" ]; then
		echo "Global or unseeded RNG calls are forbidden under game/ (seed a RandomNumberGenerator instead):" >&2
		echo "$rng_hits" >&2
		failed+=("global-rng")
	fi
fi

# --- Skipped tests -----------------------------------------------------------

# A test skipped with gdUnit4's do_skip, on a test function or on before(),
# must be quarantined (ADR 0018): its skip_reason reads
# "quarantined-by: @<github-user> #<issue>", and the issue is open.
tests=()
for script in "${scripts[@]}"; do
	case "$script" in test/*) tests+=("$script") ;; esac
done

echo "== Skipped tests" >&2
skip_failed=false
if [ "${#tests[@]}" -gt 0 ]; then
	# Prints "<file>:<line><TAB><skip_reason>" for each function signature,
	# which may span lines, whose do_skip argument isn't plain false.
	skips="$(awk '
		/^[[:space:]]*(static[[:space:]]+)?func[[:space:]]/ { sig = ""; start = FNR; in_sig = 1 }
		in_sig {
			sig = sig " " $0
			if ($0 ~ /\)[[:space:]]*(->[^:]*)?:[[:space:]]*(#.*)?$/) {
				in_sig = 0
				if (sig ~ /[(,[:space:]]_?do_skip[[:space:]]*:?=/ \
					&& sig !~ /_?do_skip[[:space:]]*:?=[[:space:]]*false[[:space:]]*[,)]/) {
					reason = ""
					if (match(sig, /_?skip_reason[[:space:]]*:?=[[:space:]]*"[^"]*"/)) {
						reason = substr(sig, RSTART, RLENGTH)
						sub(/^[^"]*"/, "", reason)
						sub(/"$/, "", reason)
					}
					print FILENAME ":" start "\t" reason
				}
			}
		}
	' "${tests[@]}")"
	while IFS=$'\t' read -r location reason; do
		[ -n "$location" ] || continue
		if [[ ! "$reason" =~ ^quarantined-by:\ @[A-Za-z0-9-]+\ \#([0-9]+)$ ]]; then
			echo "$location: skip_reason must read 'quarantined-by: @<github-user> #<issue>', not '$reason'" >&2
			skip_failed=true
			continue
		fi
		issue="${BASH_REMATCH[1]}"
		# REST, not `gh issue view`: cloud sessions' proxy refuses GraphQL.
		if ! state="$(gh api "repos/snackpackgames/Rubbley/issues/$issue" --jq .state)"; then
			echo "$location: can't look up issue #$issue with gh" >&2
			skip_failed=true
		elif [ "$state" != "open" ]; then
			echo "$location: quarantine issue #$issue is closed" >&2
			skip_failed=true
		fi
	done <<<"$skips"
fi
$skip_failed && failed+=("skipped tests")

# --- Result ------------------------------------------------------------------

if [ "${#failed[@]}" -gt 0 ]; then
	echo "Check failed: ${failed[*]}" >&2
	exit 1
fi
echo "All checks passed" >&2
