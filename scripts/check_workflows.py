"""Check the subset of GitHub Actions used by this repository, offline."""
import re
import sys
from pathlib import Path

import yaml


class WorkflowLoader(yaml.BaseLoader):
    # Keep 'on', 'off', etc. as strings. Reject duplicate keys before conversion.
    def compose_node(self, parent, index):
        if self.check_event(yaml.AliasEvent):
            raise ValueError("YAML aliases are unsupported")
        return super().compose_node(parent, index)

    def construct_mapping(self, node, deep=False):
        mapping = super().construct_mapping(node, deep)
        if len(mapping) != len(node.value):
            raise ValueError(f"duplicate key at line {node.start_mark.line + 1}")
        return mapping


def require(condition, message):
    if not condition:
        raise ValueError(message)


def keys(value, allowed, where):
    require(isinstance(value, dict), f"{where} must be a mapping")
    for key in value:
        require(key in allowed.split(), f"{where}: unsupported key {key!r}")


def permissions(value, where, publish=False):
    keys(value, "contents security-events actions", where)
    for scope, level in value.items():
        if scope == "contents" and level == "write":
            require(publish, f"{where}: contents write is reserved for release publication")
        require(level in ("none", "read", "write"), f"{where}: invalid {scope} permission")


def check_step(step, where):
    keys(step, "id name if uses run with env shell working-directory timeout-minutes", where)
    require(("run" in step) != ("uses" in step), f"{where}: expected exactly one of run or uses")
    if "uses" in step:
        require(not {"shell", "working-directory"} & step.keys(), f"{where}: run-only key")
        require(isinstance(step.get("with", {}), dict), f"{where}: invalid with")
        action = step["uses"]
        require(isinstance(action, str) and re.fullmatch(
            r"(?:actions/(?:checkout|upload-artifact|download-artifact)|github/codeql-action/(?:init|analyze))@[0-9a-f]{40}",
            action), f"{where}: unexpected action or missing commit pin")
    else:
        require("with" not in step, f"{where}: with requires uses")
        script = step["run"]
        require(isinstance(script, str) and script.strip(), f"{where}: empty run")
        require("${{" not in script, f"{where}: pass expressions via env instead of inline shell")
        require(step.get("shell", "bash") in ("bash", "pwsh", "powershell"), f"{where}: unknown shell")


def check(text):
    workflow = yaml.load(text, Loader=WorkflowLoader)
    keys(workflow, "name on permissions jobs concurrency", "workflow")
    events = workflow.get("on")
    keys(events, "push pull_request workflow_dispatch workflow_call schedule", "on")
    require(events, "missing trigger")
    for event, config in events.items():
        if event == "schedule":
            require(isinstance(config, list) and config, "expected a list of schedules")
            for item in config:
                keys(item, "cron", event)
                require(len(item.get("cron", "").split()) == 5, "expected five cron fields")
        elif config != "":
            keys(config, "branches tags" if event == "push" else "", event)
            for filters in config.values():
                require(isinstance(filters, list) and filters, "expected a nonempty filter list")
    permissions(workflow.get("permissions"), "permissions")
    jobs = workflow.get("jobs")
    require(isinstance(jobs, dict) and jobs, "expected jobs")
    dependencies = {}
    for name, job in jobs.items():
        require(re.fullmatch(r"[a-zA-Z_][\w-]*", name, re.ASCII), f"invalid job id {name}")
        keys(job, "name needs if permissions runs-on steps env timeout-minutes environment strategy uses", name)
        release = events == {"push": {"tags": ["v*"]}}
        permissions(job.get("permissions", {}), name, publish=(
            release and name == "publish" and job.get("environment") == "release" and job.get("needs") == "sign"
        ))
        needs = job.get("needs", [])
        if isinstance(needs, str):
            needs = [needs]
        require(isinstance(needs, list) and all(isinstance(n, str) and n in jobs for n in needs),
                f"{name}: unknown dependency")
        dependencies[name] = set(needs)
        if "uses" in job:
            keys(job, "name needs if permissions uses", name)
            require(job["uses"] == "./.github/workflows/ci.yml", f"{name}: unexpected workflow")
            continue
        runner = job.get("runs-on")
        signer = ["self-hosted", "windows", "mic-indicator-signing"]
        require(runner in ("ubuntu-24.04", "windows-2025") or (
            release and runner == signer and name == "sign" and job.get("environment") == "signing"
            and job.get("needs") == "checks"
        ), f"{name}: unsupported runner")
        steps = job.get("steps")
        require(isinstance(steps, list) and steps, f"{name}: expected steps")
        ids = set()
        for number, step in enumerate(steps, 1):
            check_step(step, f"{name} step {number}")
            if "id" in step:
                require(step["id"] not in ids, f"{name}: duplicate step id")
                ids.add(step["id"])

    while dependencies:
        ready = [name for name, needs in dependencies.items() if not needs]
        require(ready, "circular job dependencies")
        for name in ready:
            del dependencies[name]
        for needs in dependencies.values():
            needs.difference_update(ready)


def main():
    folder = Path(__file__).resolve().parents[1] / ".github/workflows"
    files = sorted([*folder.glob("*.yml"), *folder.glob("*.yaml")])
    if not files:
        sys.exit("No workflows found")
    failed = False
    for path in files:
        try:
            check(path.read_text(encoding="utf-8-sig"))
            print(f"Checked {path.name}")
        except (ValueError, yaml.YAMLError, TypeError, AttributeError) as error:
            print(f"{path.name}: {error}", file=sys.stderr)
            failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
