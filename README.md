# Loop Agent Kit

This directory packages the loop-engineering pattern from Addy Osmani's "Loop Engineering" article into reusable local prompts and a runner script.

The kit is intentionally small:

- `run-agent.sh` renders a template and runs it through `codex exec` or `claude --print`.
- `templates/loop.md` is the main orchestrator prompt.
- `templates/triage.md` discovers and ranks work.
- `templates/implementer.md` turns one selected task into a bounded change.
- `templates/verifier.md` reviews the result independently.
- `state/loop-state.md` is the durable memory file the loop reads and updates.

The pattern behind these files is:

- Run discovery repeatedly instead of relying on a human to re-prompt.
- Keep state outside the chat, in a file that survives each run.
- Use separate maker and checker roles.
- Prefer isolated workspaces or worktrees for parallel work.
- Verify with project commands, not self-confidence.
- Leave unresolved or unsafe work in the state file for the next run.

## Quick Start

Preview the rendered prompt without calling an agent:

```sh
/private/tmp/loop-agent-kit/run-agent.sh --dry-run \
  --template loop \
  --workspace /path/to/repo \
  "Find one high-value issue, fix it if safe, verify it, and update loop state."
```

Run with the first available supported CLI, preferring Codex:

```sh
/private/tmp/loop-agent-kit/run-agent.sh \
  --template loop \
  --workspace /path/to/repo \
  "Triage recent failures and implement the safest small fix."
```

Force a specific engine:

```sh
/private/tmp/loop-agent-kit/run-agent.sh --engine codex --template triage "Find the next best task."
/private/tmp/loop-agent-kit/run-agent.sh --engine claude --template verifier "Review the current diff."
```

Read the prompt from stdin:

```sh
printf '%s\n' "Inspect open TODOs and produce a ranked task list." \
  | /private/tmp/loop-agent-kit/run-agent.sh --template triage
```

## Options

```text
--engine auto|codex|claude   Agent CLI to use. Default: auto.
--template NAME              Template in templates/ without .md. Default: loop.
--workspace DIR              Working directory for the agent. Default: current directory.
--state FILE                 Durable state file. Default: state/loop-state.md.
--model MODEL                Optional model passed to the selected CLI.
--dry-run                    Print the rendered prompt and exit.
--help                       Show script help.
```

## Suggested Loop Shapes

Daily discovery:

```sh
/private/tmp/loop-agent-kit/run-agent.sh --template triage \
  "Inspect this repository for fresh failures, stale TODOs, and small high-impact fixes."
```

Maker/checker split:

```sh
/private/tmp/loop-agent-kit/run-agent.sh --template implementer \
  "Implement task LOOP-001 from the state file."

/private/tmp/loop-agent-kit/run-agent.sh --template verifier \
  "Verify the current diff for task LOOP-001."
```

Full autonomous pass:

```sh
/private/tmp/loop-agent-kit/run-agent.sh --template loop \
  "Run one complete loop pass: triage, choose one bounded task, implement if safe, verify, and update state."
```

## Cron Example

Use `--dry-run` first. After validating the prompt and permissions, schedule a recurring triage run:

```cron
15 9 * * 1-5 /private/tmp/loop-agent-kit/run-agent.sh --template triage --workspace /path/to/repo "Run daily repo triage and update the loop state."
```

Do not schedule unattended write-capable loops until the verifier prompt and project test commands are reliable for that repository.
