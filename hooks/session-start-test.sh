#!/bin/bash
# session-start-test.sh - Tests for the SessionStart hook JSON payload
#
# Validates the payload against the real Claude Code SessionStart contract:
# context is injected only via hookSpecificOutput.additionalContext (with
# hookEventName "SessionStart"). Asserting on the actual injected field is what
# keeps this test honest — a {priority,message} shape would parse fine here yet
# never reach the session, so we check the field Claude Code truly consumes.

set -euo pipefail

tmp_payload="$(mktemp)"
trap 'rm -f "$tmp_payload"' EXIT

has_jq=0
if command -v jq >/dev/null 2>&1; then
  has_jq=1
fi

payload="$(bash hooks/session-start.sh)"
printf '%s' "$payload" > "$tmp_payload"

HAS_JQ="$has_jq" PAYLOAD_PATH="$tmp_payload" node <<'NODE'
const fs = require('fs');

const payload = JSON.parse(fs.readFileSync(process.env.PAYLOAD_PATH, 'utf8'));
const hasJq = process.env.HAS_JQ === '1';

const out = payload.hookSpecificOutput;
if (!out || out.hookEventName !== 'SessionStart') {
  throw new Error('payload is missing hookSpecificOutput.hookEventName "SessionStart" (context would not be injected)');
}
const ctx = out.additionalContext;
if (typeof ctx !== 'string' || ctx.length === 0) {
  throw new Error('payload is missing hookSpecificOutput.additionalContext');
}

if (hasJq) {
  if (!ctx.includes('agent-skills loaded.')) {
    throw new Error('additionalContext is missing startup preface');
  }

  if (!ctx.includes('# Using Agent Skills')) {
    throw new Error('additionalContext is missing using-agent-skills content');
  }
} else {
  if (!ctx.includes('jq is required')) {
    throw new Error('additionalContext is missing jq fallback guidance');
  }
}

console.log('session-start JSON payload OK');
NODE
