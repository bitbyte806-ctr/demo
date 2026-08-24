#!/usr/bin/env bash
# Aether Ghost Engine — public integrity demo.
# Usage: ./demo.sh [path-to-aether-linux]
# Starts the engine, runs 3 translations, verifies the audit chain,
# then forges history and shows the verifier catching it.
set -uo pipefail

BIN="${1:-./aether-linux}"
PORT=8091   # demo port; keeps clear of anything else on the box
KEY="dem0key-demokey-demokey-demokey-demokey"
DIR="$(cd "$(dirname "$0")" && pwd)"
# Payloads may live in samples/ (git clone) or repo root (web upload)
if [ -d "$DIR/samples" ]; then SAMPLES="$DIR/samples"; else SAMPLES="$DIR"; fi
WORK="$(mktemp -d /tmp/aether-demo.XXXXXX)"
trap 'kill $SRV_PID 2>/dev/null; rm -rf "$WORK"' EXIT

say() { printf '%s\n' "$*"; }
fail() { say "❌ $*"; exit 1; }

[ -x "$BIN" ] || fail "engine binary not found at $BIN (download it from Releases)"
BIN="$(readlink -f "$BIN")"

say "════════ AETHER INTEGRITY DEMO ════════"

# ── 1. Start engine in evaluation mode (no license required) ────────────────
cd "$WORK"   # engine writes ./logs/audit relative to CWD
mkdir -p logs/audit config
cp "$SAMPLES/demo-adapter-config.json" config/adapter_config.json
AETHER_PORT=$PORT AETHER_API_KEY=$KEY setsid nohup "$BIN" > "$WORK/engine.log" 2>&1 < /dev/null &
SRV_PID=$!
for i in $(seq 1 20); do
  curl -s --max-time 2 "http://127.0.0.1:$PORT/health" | grep -q healthy && break
  sleep 1
done
curl -s --max-time 3 "http://127.0.0.1:$PORT/health" | grep -q healthy \
  || fail "engine did not become healthy"
# Adapters initialize asynchronously — wait until our three source rails are emission-ready
for i in $(seq 1 30); do
  OK=$(curl -s --max-time 2 "http://127.0.0.1:$PORT/config/readiness" | python3 -c "
import sys,json
ar=json.load(sys.stdin)['adapterReadiness']
print(int(all(ar[r]['emissionReady'] for r in ['SWIFT','FEDWIRE','ISO8583'])))" 2>/dev/null)
  [ "$OK" = "1" ] && break
  sleep 1
done
[ "$OK" = "1" ] || fail "adapters never became emission-ready"
say "[1/4] Engine started ..................... healthy (evaluation mode)"

# ── 2. Translate across three very different rails ──────────────────────────
tr() { # tr <name> <json-file>
  R=$(curl -s --max-time 10 -X POST "http://127.0.0.1:$PORT/api/v1/translate" \
      -H 'Content-Type: application/json' -H "x-api-key: $KEY" \
      --data-binary @"$SAMPLES/$2")
  echo "$R" | python3 -c "import sys,json;d=json.load(sys.stdin);exit(0 if d.get('success') else 1)" \
    || fail "translation failed: $1"
  say "      $1 ......... emitted"
}
say "[2/4] Translating across rails:"
tr "SWIFT MT103 → ACH NACHA"        swift-to-ach.json
tr "FEDWIRE → SEPA pacs.008"        fedwire-to-sepa.json
tr "ISO8583 → MASTERCARD"           iso8583-to-mastercard.json

# ── 3. Verify the audit chain ────────────────────────────────────────────────
sleep 6   # allow audit flush
AUDIT_TODAY=$(date -u +%Y-%m-%d)
cp -r logs/audit audit-copy
N=$(grep -c "\"eventType\":\"TRANSLATION\"" "audit-copy/audit-$AUDIT_TODAY.jsonl" || true)
[ "${N:-0}" -ge 3 ] || fail "expected ≥3 TRANSLATION audit events, found ${N:-0}"
python3 "$DIR/audit-verify.py" --log-dir audit-copy | grep -q "ALL AUDIT LOGS PASSED" \
  || fail "chain verification failed before tampering?!"
say "[3/4] Audit trail ........................ ${N} TRANSLATION events, chain VALID"

# ── 4. Forge history → verifier must catch it ──────────────────────────────
python3 - "audit-copy/audit-$AUDIT_TODAY.jsonl" << 'EOF'
import json, sys
p = sys.argv[1]
lines = open(p).read().splitlines()
for i, l in enumerate(lines):
    d = json.loads(l)
    if d.get('eventType') == 'TRANSLATION':
        d['metadata']['sourceProtocol'] = 'FORGED-RAIL'   # rewrite history
        lines[i] = json.dumps(d)
        break
open(p, 'w').write('\n'.join(lines) + '\n')
EOF
VOUT="$(python3 "$DIR/audit-verify.py" --log-dir audit-copy)"
if printf '%s' "$VOUT" | grep -qE "INVALID|errors: [1-9]"; then
  say "[4/4] Forge test: editing entry #2 ....... verifier: INVALID ✗ CAUGHT"
else
  printf '%s\n' "$VOUT"
  fail "forged entry was NOT detected — integrity broken"
fi
say ""
say "════════ If we can't fake the past, neither can anyone else ════════"
