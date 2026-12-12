#!/usr/bin/env bash
# Mirrors .claude/skills/ into .agents/skills/, where agents other than
# Claude Code look for skills. .claude/skills/ is the only source, and
# `npx skills` keeps targeting it; never edit the mirror by hand.
#
#   scripts/sync-skills.sh          # make .agents/skills/ an exact copy
#   scripts/sync-skills.sh --check  # exit 1 if the mirror has drifted
#
# The copy is exact: files the source lacks are deleted from the mirror.
# --check ignores CRLF versus LF, because git normalizes both trees to LF on
# commit and a Windows checkout can still hold CRLF on disk.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source_dir="$root/.claude/skills"
mirror_dir="$root/.agents/skills"

case "${1:-}" in
	"")
		rm -rf "$mirror_dir"
		mkdir -p "$(dirname "$mirror_dir")"
		cp -Rp "$source_dir" "$mirror_dir"
		;;
	--check)
		if ! diff -r -q --strip-trailing-cr "$source_dir" "$mirror_dir" >&2; then
			echo ".agents/skills/ has drifted from .claude/skills/; run scripts/sync-skills.sh" >&2
			exit 1
		fi
		;;
	*)
		echo "Usage: scripts/sync-skills.sh [--check]" >&2
		exit 2
		;;
esac
