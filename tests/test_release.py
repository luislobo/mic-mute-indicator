import json
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml

from scripts.check_workflows import WorkflowLoader, check


ROOT = Path(__file__).resolve().parents[1]
RELEASE = (ROOT / ".github/workflows/release.yml").read_text()
CI = (ROOT / ".github/workflows/ci.yml").read_text()


def bash(script, **variables):
    return subprocess.run(["bash", "-eo", "pipefail", "-c", script], env=variables,
                          capture_output=True, text=True).returncode


class ReleaseTests(unittest.TestCase):
    def test_tag_guard(self):
        guard = yaml.load(RELEASE, Loader=WorkflowLoader)["jobs"]["review"]["steps"][0]["run"]
        for tag, reviewed, expected in [
            ("v0.1.0", "abc", True), ("v255.255.65534", "abc", True),
            ("v1.2.3", "", False), ("v1.2.3", "other", False),
            ("v1.2.3-rc", "abc", False), ("v1.02.0", "abc", False),
            ("v256.0.0", "abc", False), ("v1.2.65535", "abc", False),
        ]:
            with self.subTest(tag=tag, reviewed=reviewed):
                result = bash(guard, GITHUB_REPOSITORY="luislobo/mic-mute-indicator",
                              GITHUB_REF_NAME=tag, GITHUB_SHA="abc", REVIEWED_SHA=reviewed)
                self.assertEqual(result == 0, expected)

    def test_analysis_gate(self):
        gate = yaml.load(CI, Loader=WorkflowLoader)["jobs"]["codeql"]["steps"][-1]["run"]
        with tempfile.TemporaryDirectory() as folder:
            self.assertNotEqual(bash(gate, RESULTS=folder), 0)
            report = Path(folder) / "test.sarif"
            for runs, expected in [([], False), ([{"results": []}], True),
                                   ([{"results": [{"level": "error"}]}], False)]:
                report.write_text(json.dumps({"runs": runs}))
                self.assertEqual(bash(gate, RESULTS=folder) == 0, expected)

    def test_privileged_jobs_require_tag_and_environment(self):
        check(RELEASE)
        for before, after in [("tags: ['v*']", "branches: ['master']"),
                              ("environment: signing", "environment: testing"),
                              ("needs: sign\n", "needs: checks\n")]:
            with self.subTest(change=after), self.assertRaises(ValueError):
                check(RELEASE.replace(before, after))
