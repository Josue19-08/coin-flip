"""Run with: python3 -m unittest discover scripts"""
import unittest

from next_version import next_version, notes, parse


class NextVersionTests(unittest.TestCase):
    def version(self, *messages):
        return next_version("1.2.3", parse(messages))

    def test_the_biggest_change_decides(self):
        self.assertEqual(self.version("fix: a"), "1.2.4")
        self.assertEqual(self.version("fix: a", "feat(login): b"), "1.3.0")
        self.assertEqual(self.version("feat: b", "fix(core)!: c"), "2.0.0")
        self.assertEqual(self.version("refactor: d\n\nBREAKING CHANGE: e"), "2.0.0")

    def test_commits_that_do_not_change_the_product_make_no_release(self):
        self.assertIsNone(self.version("docs: a", "ci: b", "Merge branch 'x'"))

    def test_notes_are_grouped_by_type(self):
        text = notes(parse(["fix(cards): b", "docs: hidden", "feat: a"]))

        self.assertEqual(text, "## New\n\n- a\n\n## Fixed\n\n- **cards:** b")


if __name__ == "__main__":
    unittest.main()
