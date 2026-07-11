#!/usr/bin/env bash
# Executor dispatch with model fallback.
#
# Usage: exec.sh <prompt-file> [workdir]
#
# Tries each model in AGENT_HARNESS_EXEC_MODELS (space-separated) against the
# codex CLI. On success prints EXECUTOR_USED=<model> and exits 0.
# Exit codes:
#   0 - a codex model succeeded
#   3 - codex CLI not installed / not authenticated  -> orchestrator must
#       fall back to a Claude subagent (prints NO_EXECUTOR)
#   4 - all models in the chain failed               -> same fallback
set -uo pipefail

PROMPT_FILE="${1:?usage: exec.sh <prompt-file> [workdir]}"
WORKDIR="${2:-$(pwd)}"
MODELS="${AGENT_HARNESS_EXEC_MODELS:-gpt-5.6-codex gpt-5-codex}"
SANDBOX="${AGENT_HARNESS_CODEX_SANDBOX:-workspace-write}"
TIMEOUT_S="${AGENT_HARNESS_EXEC_TIMEOUT:-1200}"

if ! command -v codex >/dev/null 2>&1; then
  echo "NO_EXECUTOR: codex CLI not found" >&2
  echo "NO_EXECUTOR"
  exit 3
fi

try_model() {
  local model_args=()
  [ -n "$1" ] && model_args=(--model "$1")
  timeout "$TIMEOUT_S" codex exec "${model_args[@]}" \
    --sandbox "$SANDBOX" -C "$WORKDIR" - <"$PROMPT_FILE"
}

for m in $MODELS; do
  echo "harness: trying executor model '$m'" >&2
  if try_model "$m"; then
    echo "EXECUTOR_USED=$m"
    exit 0
  fi
  echo "harness: model '$m' failed, falling back" >&2
done

# Last resort inside the codex family: whatever the CLI defaults to.
echo "harness: trying codex default model" >&2
if try_model ""; then
  echo "EXECUTOR_USED=codex-default"
  exit 0
fi

echo "NO_EXECUTOR: all codex models failed ($MODELS)" >&2
echo "NO_EXECUTOR"
exit 4
