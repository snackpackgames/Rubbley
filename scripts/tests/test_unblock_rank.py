# Ported from snackpackgames/fiber scripts/tests/test_unblock_rank.py @ 8b02a6b5. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
"""Tests for scripts/unblock_rank.py. Run: python3 -m unittest discover -s scripts/tests"""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import unblock_rank  # noqa: E402
from pr_triage_rules import REPO  # noqa: E402


class FakeGitHub:
	"""blocks: {issue: [(blocked issue, state)]}; blocked_by: {issue: [state]}."""

	def __init__(self, blocks=None, blocked_by=None, issues=(), prs=()):
		self.blocks, self.blocked_by, self.issues, self.prs = blocks or {}, blocked_by or {}, list(issues), list(prs)
		self.calls = []

	def get(self, path):
		self.calls.append(path)
		number = int(path.split("/issues/")[1].split("/")[0])
		if path.endswith("/blocking"):
			return [{"number": n, "state": state} for n, state in self.blocks.get(number, [])]
		return [{"state": state} for state in self.blocked_by.get(number, [])]

	def get_list(self, path):
		return self.issues if "/issues?" in path else self.prs


def issue(number, created="2026-11-01T00:00:00Z", assignees=(), title="t"):
	return {"number": number, "created_at": created, "assignees": list(assignees), "title": title}


class DownstreamTest(unittest.TestCase):
	def test_follows_chains(self):
		graph = unblock_rank.Graph(FakeGitHub(blocks={1: [(2, "open")], 2: [(3, "open"), (4, "open")]}))
		self.assertEqual(graph.downstream([1]), {2, 3, 4})

	def test_ignores_closed_edges(self):
		graph = unblock_rank.Graph(FakeGitHub(blocks={1: [(2, "closed"), (3, "open")]}))
		self.assertEqual(graph.downstream([1]), {3})

	def test_cycles_terminate(self):
		graph = unblock_rank.Graph(FakeGitHub(blocks={1: [(2, "open")], 2: [(1, "open")]}))
		self.assertEqual(graph.downstream([1]), {2})

	def test_shared_downstream_counts_once(self):
		graph = unblock_rank.Graph(FakeGitHub(blocks={1: [(3, "open")], 2: [(3, "open")]}))
		self.assertEqual(graph.downstream([1, 2]), {3})

	def test_edges_are_fetched_once(self):
		github = FakeGitHub(blocks={1: [(2, "open")]})
		graph = unblock_rank.Graph(github)
		graph.downstream([1])
		graph.downstream([1])
		self.assertEqual(github.calls.count(f"repos/{REPO}/issues/1/dependencies/blocking"), 1)


class RankTest(unittest.TestCase):
	def test_most_unblocked_first_then_oldest(self):
		items = [issue(1, "2026-11-03T00:00:00Z"), issue(2, "2026-11-01T00:00:00Z"), issue(3, "2026-11-02T00:00:00Z")]
		scores = {1: 5, 2: 0, 3: 0}
		self.assertEqual([i["number"] for i in unblock_rank.rank(items, lambda i: scores[i["number"]])], [1, 2, 3])


class TakeableTest(unittest.TestCase):
	def test_filters_assigned_claimed_and_blocked(self):
		github = FakeGitHub(
			blocked_by={4: ["open"], 5: ["closed"]},
			issues=[issue(1), issue(2, assignees=["brebory"]), issue(3), issue(4), issue(5),
				{**issue(6), "pull_request": {}}],
			prs=[{"body": "Implements it.\n\nCloses #3"}],
		)
		takeable = unblock_rank.takeable_issues(github, unblock_rank.Graph(github))
		self.assertEqual([i["number"] for i in takeable], [1, 5])

	def test_closed_by_reads_closing_links(self):
		self.assertEqual(unblock_rank.closed_by({"body": "Fixes #12 and resolves snackpackgames/Rubbley#7"}), [7, 12])
		self.assertEqual(unblock_rank.closed_by({"body": None}), [])

	def test_closed_by_ignores_other_repos(self):
		self.assertEqual(unblock_rank.closed_by({"body": "Closes snackpackgames/fiber#9"}), [])


if __name__ == "__main__":
	unittest.main()
