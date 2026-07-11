# Model chains and overrides

## Chains

| Role | Chain (first reachable wins) |
|---|---|
| Orchestrator | Claude Fable 5 → Claude Opus → Claude Sonnet (whatever the session runs on; subagents may pass `model: opus|sonnet|haiku`) |
| Executor | `gpt-5.6-codex` → `gpt-5-codex` → codex CLI default → Claude `general-purpose` subagent |
| Adversarial Reviewer | opposite family of the model that produced the diff, walking that family's chain |
| Verifier | Claude subagent (cheap tier is fine — it runs commands and reports) |

Model IDs drift; the chain is configuration, not doctrine. Update the env var
before editing this file.

## Environment overrides

| Variable | Default | Meaning |
|---|---|---|
| `AGENT_HARNESS_EXEC_MODELS` | `gpt-5.6-codex gpt-5-codex` | space-separated codex model chain |
| `AGENT_HARNESS_CODEX_SANDBOX` | `workspace-write` | codex `--sandbox` mode |
| `AGENT_HARNESS_EXEC_TIMEOUT` | `1200` | per-attempt timeout, seconds |

## Availability probes

- Codex: `command -v codex` then `codex exec --model <m> - <<< "reply OK"`.
  Auth errors and model-not-found are hard failures → next in chain.
- Claude subagents: always available inside a Claude Code session; only the
  tier can vary.

## What counts as "failure" for fallback

Hard (fall back): binary missing, non-zero exit from auth/quota/model-not-found,
timeout after one retry.
Soft (do NOT fall back): compiles-but-wrong output, incomplete step, style
issues. Those go through the adversarial-review loop as findings.
