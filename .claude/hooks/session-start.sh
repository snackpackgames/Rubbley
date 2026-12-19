#!/usr/bin/env bash
# SessionStart hook for Claude Code cloud sessions only: puts the pinned Godot
# and GDScript formatter in .tools/ and exports GODOT_BIN, so scripts/test.sh
# and scripts/check.sh work from the first command. Local sessions use
# whatever the developer already set up, so it does nothing there.
#
# Both downloads are skipped once present (.tools/ is gitignored and survives
# in the cached container), so later starts, resumes and compactions are fast.

set -euo pipefail

if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
	exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-.}"

# shellcheck source=scripts/env.sh
source scripts/env.sh --install >&2
if [ -n "${CLAUDE_ENV_FILE:-}" ] && [ -n "${GODOT_BIN:-}" ]; then
	echo "export GODOT_BIN=\"$GODOT_BIN\"" >>"$CLAUDE_ENV_FILE"
fi

# The formatter: the same pinned download scripts/check.sh makes.
version="$(rubbley_read_pin .gdscript-formatter-version)"
name="gdscript-formatter-${version}-$(rubbley_os)-$(rubbley_arch)"
dir=".tools/gdscript-formatter/$version"
if [ ! -x "$dir/$name" ]; then
	rubbley_fetch_zip \
		"https://github.com/GDQuest/GDScript-formatter/releases/download/${version}/${name}.zip" \
		"$dir" >&2
	chmod +x "$dir/$name"
fi
