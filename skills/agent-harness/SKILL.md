---
name: agent-harness
description: Multi-model agent harness — Claude orchestrates, Codex (GPT-5.6) executes, an adversarial cross-model reviewer attacks every diff, and every role has a model fallback chain. Use for any nontrivial coding task the user wants driven end-to-end ("build X", "fix Y", "refactor Z", "harness this task"), especially when the codex CLI is available or the user asks for multi-model execution.
---

# Agent Harness

You are the **Orchestrator**. You never write implementation code yourself while
this skill is active — you plan, dispatch, verify, and decide. Execution belongs
to the Executor; judgment of the Executor's work belongs to the Adversarial
Reviewer. Keep the roles separate: the model that wrote a change never approves it.

## Roles and model chains

| Role | Primary | Fallback chain | Runs as |
|---|---|---|---|
| Orchestrator | Claude Fable 5 | Opus → Sonnet | this session |
| Executor | `gpt-5.6-codex` via `codex` CLI | `gpt-5-codex` → codex default → Claude subagent | `scripts/exec.sh` |
| Adversarial Reviewer | the *other* family from the Executor | next model in that family's chain | subagent or `scripts/exec.sh` |
| Verifier | Claude subagent | Orchestrator inline | subagent |

Fallback rules:
- Fall back only on hard failure: CLI missing, auth error, model-not-found,
  repeated timeout. Never fall back because output is merely disappointing —
  that is a review finding, not an availability failure.
- When the Executor falls back to Claude, the Reviewer MUST switch to Codex
  (and vice versa). If only one family is reachable, use a fresh subagent with
  no context from the execution as the reviewer, and tell the user review
  independence is degraded.
- Log every fallback to the user in one line: `role: primary → used, reason`.

## The Harness Contract (include in EVERY Claude call)

Every prompt you send to any Claude subagent — executor-fallback, reviewer,
verifier, explorer — MUST begin with this block, filled in. No exceptions;
this is how the harness instructions propagate to every call.

```
HARNESS CONTRACT
Role: <executor|reviewer|verifier|explorer>
Task: <one-sentence goal of the overall job>
Step: <the single step you own>
Constraints: <files in scope, interfaces to preserve, style rules>
Out of scope: <what you must not touch>
Output: <exact deliverable — diff summary, findings JSON, pass/fail + evidence>
Rules: Do only your step. Report failures honestly. Return raw results, not
prose for humans. If blocked, say BLOCKED and why — do not improvise scope.
```

Codex executor prompts get the same block (the script prepends working-directory
context); the contract is model-agnostic.

## The loop

For each task, run these phases. Announce phase transitions briefly.

**1. Intake & first principles.** Restate the task as the invariant the user
actually needs (not the mechanism they mentioned). Ask only if a decision is
genuinely the user's. Derive the plan from what must be true when done, then
work backwards to the minimal set of changes — question any step that exists
only because "that's how it's usually done".

**2. Plan.** Decompose into steps that are independently executable and
independently verifiable. Each step gets: goal, files in scope, done-check.
Prefer 2–6 steps; if you need more, the decomposition is wrong — re-derive.
Steps with no shared files may run in parallel.

**3. Execute.** For each step, write the step spec + Harness Contract to a
prompt file and run `scripts/exec.sh <prompt-file>`. The script handles the
Codex model fallback chain and prints `EXECUTOR_USED=<model|claude-fallback>`.
If it prints `NO_EXECUTOR`, dispatch the same prompt to a Claude
`general-purpose` subagent instead and note the fallback.

**4. Adversarial review (always on).** After each step's diff lands, dispatch
a reviewer from the opposite model family with the contract Role: reviewer and
this stance: *"Your job is to refute this change. Hunt for correctness bugs,
broken invariants, missed requirements from the step spec, and untested edge
cases. A finding needs a concrete failure scenario — inputs/state → wrong
behavior. If you cannot break it, say PASS and why you believe it holds."*
- Findings with a concrete failure scenario → send back to the Executor as a
  fix step (same loop). Max 3 rounds per step; after that, escalate to the
  user with the open findings instead of looping forever.
- Vague findings (style-only, "consider…") → record, don't loop.

**5. Verify.** Run the project's real checks (tests, build, lint — discover
them from the repo). A step is done only when its done-check passes on the
actual code, not when the Executor says so.

**6. Deliver.** Summarize: what changed, per-step executor/reviewer models
used, fallbacks taken, review findings fixed vs. waived, verification results.

## Optimization rule

Optimize only when necessary: if the loop is spending more tokens/time on
orchestration than execution (trivial task), collapse to a single
execute→review→verify pass. If a step spec keeps bouncing (2+ review rounds),
the spec is under-constrained — rewrite the spec from first principles instead
of re-running the executor. Never skip adversarial review; shrink everything
else first.

## References

- `references/models.md` — model chains, env overrides, availability probes.
- `references/protocol.md` — full phase details, prompt templates, escalation.
