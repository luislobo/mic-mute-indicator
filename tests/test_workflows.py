import unittest

import yaml

from scripts.check_workflows import check


VALID = """
on:
  push:
permissions:
  contents: read
jobs:
  verify:
    runs-on: ubuntu-24.04
    steps:
      - run: echo ok
  build:
    needs: verify
    runs-on: windows-2025
    steps:
      - uses: actions/checkout@aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
"""


class WorkflowTests(unittest.TestCase):
    def test_valid(self):
        check(VALID)

    def test_errors(self):
        for original, replacement, message in [
            ("push:", "pushh:", "unsupported key"),
            ("push:", "push:\n  push:", "duplicate"),
            ("read", "all", "permission"),
            ("needs: verify", "needs: absent", "dependency"),
            ("verify:", "verify:\n    needs: build", "circular"),
            ("runs-on:", "run-on:", "unsupported key"),
            ("run: echo ok", "name: empty", "exactly one"),
            ("run: echo ok", "run: ok\n        uses: foo", "exactly one"),
            ("echo ok", "echo ${{ github.event.issue.title }}", "inline shell"),
            ("a" * 40, "v7", "pin"),
            ("actions/checkout", "unknown/checkout", "unexpected action"),
            ("uses:", "shell: bash\n        uses:", "run-only"),
        ]:
            with self.subTest(replacement=replacement), self.assertRaisesRegex(ValueError, message):
                check(VALID.replace(original, replacement))

    def test_invalid_yaml(self):
        with self.assertRaises(yaml.YAMLError):
            check(VALID + "broken: [")
