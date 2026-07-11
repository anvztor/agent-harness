# agent-harness

A Claude Code **skill** that turns any coding task into a multi-model pipeline:

- **Claude (Fable 5)** orchestrates — first-principles plan, step specs, dispatch, final verification.
- **Codex (GPT‑5.6)** executes — each step runs through the `codex` CLI.
- **Adversarial review is always on** — every diff is attacked by a reviewer from the *opposite* model family, with a concrete-failure-scenario bar for findings.
- **Model fallback everywhere** — executor falls through `gpt-5.6-codex → gpt-5-codex → codex default → Claude subagent`; the reviewer swaps families to stay independent; every fallback is logged.
- **Every Claude call follows the instructions** — a mandatory Harness Contract block is prepended to every subagent/executor prompt so the harness rules propagate to each call.

## Install

As a plugin (recommended — works in every project):

```
/plugin marketplace add anvztor/agent-harness
/plugin install agent-harness@agent-harness
```

Or copy the skill into a single project:

```
mkdir -p .claude/skills
cp -r skills/agent-harness .claude/skills/
```

## Requirements

- Claude Code (the skill runs there; Claude needs no extra setup).
- [`codex` CLI](https://github.com/openai/codex) installed and authenticated for GPT execution. Without it, the harness still works — execution falls back to Claude subagents and review independence is flagged as degraded.

## Use

In Claude Code:

```
/agent-harness build a rate limiter for the API gateway
```

or just describe a nontrivial task and ask for it to be "harnessed". The loop:

```
intake (first principles) → plan → execute (codex) → adversarial review → verify → deliver
```

Review findings with a concrete failure scenario loop back to the executor (max 3 rounds per step, then escalate). Steps are done when their done-check passes on real code, never on the executor's say-so.

## Configuration

| Env var | Default | Meaning |
|---|---|---|
| `AGENT_HARNESS_EXEC_MODELS` | `gpt-5.6-codex gpt-5-codex` | executor model chain |
| `AGENT_HARNESS_CODEX_SANDBOX` | `workspace-write` | codex sandbox mode |
| `AGENT_HARNESS_EXEC_TIMEOUT` | `1200` | per-attempt timeout (s) |

## Layout

```
skills/agent-harness/SKILL.md          the skill Claude follows
skills/agent-harness/scripts/exec.sh   codex dispatch with model fallback
skills/agent-harness/references/       full protocol + model chain docs
.claude-plugin/                        plugin + marketplace manifests
```
