# Harness protocol — full detail

The SKILL.md loop, expanded. Read this when a task is large, a step keeps
bouncing in review, or you need the exact prompt templates.

## Phase 1 — Intake & first principles

Produce three lines before planning anything:

1. **Invariant**: what must be true when this task is done, stated without
   reference to any particular implementation.
2. **Evidence**: how we will observe that it is true (command, test, behavior).
3. **Smallest change**: the minimal diff that could make (1) true. Everything
   in the plan must justify itself against this baseline.

If the user's request names a mechanism ("add a cache") rather than an outcome,
derive the outcome ("p95 latency under X") and confirm only if the gap changes
the work.

## Phase 2 — Plan

Each step is a JSON-ish spec you will paste into prompts:

```
STEP <n>
Goal: <one sentence>
Files in scope: <paths or globs>
Interfaces to preserve: <signatures, wire formats, CLI flags>
Done-check: <command or observable behavior that proves the step>
```

Steps must be independently verifiable — if two steps can only be checked
together, merge them. Steps touching disjoint files may execute in parallel.

## Phase 3 — Execute

Executor prompt file layout (Codex and Claude-fallback identical):

```
HARNESS CONTRACT
Role: executor
Task: <overall goal>
Step: <STEP n spec verbatim>
Constraints: <from spec>
Out of scope: <everything not in Files-in-scope>
Output: summary of files changed + how the done-check is satisfied
Rules: Do only your step. Report failures honestly. Return raw results, not
prose for humans. If blocked, say BLOCKED and why — do not improvise scope.

<any repo context the executor needs: relevant file excerpts, conventions>
```

Run `scripts/exec.sh prompt.txt <repo-root>`. Read `EXECUTOR_USED=` from
stdout and record it. On `NO_EXECUTOR`, send the identical prompt to a Claude
`general-purpose` subagent and record `EXECUTOR_USED=claude-fallback`.

## Phase 4 — Adversarial review

Reviewer prompt (opposite family from whoever produced the diff):

```
HARNESS CONTRACT
Role: reviewer
Task: <overall goal>
Step: <STEP n spec verbatim>
Constraints: review only the diff below against the step spec
Out of scope: proposing redesigns; style nits without a failure mode
Output: JSON list of findings [{summary, failure_scenario, file, line}] or PASS with reasoning
Rules: Your job is to REFUTE this change. A finding requires a concrete
failure scenario: inputs/state -> wrong behavior. If you cannot break it,
say PASS and why you believe it holds.

<the diff, plus the surrounding code the diff touches>
```

Triage:
- Finding with concrete failure scenario → becomes a fix step for the
  Executor. Same execute→review cycle, max 3 rounds per step.
- After round 3, stop and escalate to the user with open findings — a spec
  that bounces 3 times is under-constrained; rewrite the spec, don't grind.
- PASS → proceed to verify. A PASS from the same family as the author is
  degraded review; flag it in the final summary.

## Phase 5 — Verify

Discover the project's real checks (package.json scripts, Makefile, CI
config) and run them. The verifier subagent gets Role: verifier and returns
pass/fail per done-check with command output as evidence. Executor claims are
never evidence.

## Phase 6 — Deliver

Final summary must include, per step: executor model used, reviewer model
used, rounds of review, findings fixed vs. waived, done-check result. Plus a
one-line entry for every fallback taken and why.

## Escalation rules

Ask the user only when: a review finding survives 3 rounds; the invariant
turns out to conflict with existing behavior someone may depend on; or both
model families are unreachable for a role. Everything else, decide and log.
