#!/bin/bash
# ABOUTME: Queries the Cursor CLI in headless ask mode using subscription auth
# ABOUTME: Availability is gated on the Cursor CLI binary being on PATH

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../lib/verbosity.sh"
source "$SCRIPT_DIR/../lib/providers.sh"

verbosity_prefix VERBOSITY_PREFIX "${COUNCIL_VERBOSITY:-standard}"

PROMPT="${1:-}"

if [[ -z "$PROMPT" ]]; then
    echo "Error: No prompt provided" >&2
    exit 1
fi

if ! CURSOR_BIN=$(cursor_cli_binary); then
    echo "Error: Cursor CLI not found on PATH (tried CURSOR_CLI_BIN, cursor-agent, agent, cursor-agent.ps1, agent.ps1)" >&2
    exit 1
fi

RUNNER=("$CURSOR_BIN")
if [[ "$CURSOR_BIN" == *.ps1 ]]; then
    if command -v pwsh >/dev/null 2>&1; then
        RUNNER=(pwsh -NoProfile -ExecutionPolicy Bypass -File "$CURSOR_BIN")
    elif command -v powershell.exe >/dev/null 2>&1; then
        RUNNER=(powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$CURSOR_BIN")
    else
        echo "Error: Cursor CLI PowerShell shim found, but neither pwsh nor powershell.exe is on PATH" >&2
        exit 1
    fi
fi

SYSTEM="${VERBOSITY_PREFIX:+$VERBOSITY_PREFIX }$BASE_SYSTEM_PROMPT"
FULL_PROMPT="${SYSTEM}

${PROMPT}"

# Keep Cursor read-only for council usage. The council needs an opinionated
# response, not another agent modifying the caller's working tree.
ARGS=(-p --mode ask --output-format text --trust)

if [[ -n "${CURSOR_MODEL:-}" ]]; then
    ARGS+=(--model "$CURSOR_MODEL")
fi

ARGS+=("$FULL_PROMPT")

ERR_TMP=$(mktemp)
trap 'rm -f "$ERR_TMP"' EXIT

if RESPONSE=$("${RUNNER[@]}" "${ARGS[@]}" 2>"$ERR_TMP"); then
    echo "$RESPONSE"
else
    ERR_MSG=$(tr '\n' ' ' < "$ERR_TMP" | head -c 500)
    echo "Error from Cursor CLI: ${ERR_MSG:-non-zero exit}" >&2
    exit 1
fi
