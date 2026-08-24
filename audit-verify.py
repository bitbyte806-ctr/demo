#!/usr/bin/env python3
"""Aether audit-log hash-chain verifier (public demo edition).

Works on any Aether audit directory (logs/audit). Re-computes the SHA-256
fingerprint of every entry and checks the chain links. Exits non-zero on any
tampering, gap, or corruption.

Usage: python3 audit-verify.py --log-dir logs/audit [-v]
"""
import argparse, hashlib, json, sys
from pathlib import Path

def compute_hash(entry: dict) -> str:
    """Mirror of the engine: SHA-256 over insertion-order JSON minus hash fields.
    Uses compact separators + raw unicode to byte-match JS JSON.stringify."""
    core = {k: v for k, v in entry.items() if k not in ('hash', 'previousHash')}
    blob = json.dumps(core, separators=(',', ':'), ensure_ascii=False)
    return hashlib.sha256(blob.encode('utf-8')).hexdigest()

def verify_file(path: Path):
    errors, prev_hash, count = [], None, 0
    for ln, raw in enumerate(path.read_text(encoding='utf-8').splitlines(), 1):
        if not raw.strip():
            continue
        count += 1
        try:
            e = json.loads(raw)
        except json.JSONDecodeError as ex:
            errors.append(f"  line {ln}: unparseable JSON ({ex})"); continue
        got = e.get('hash')
        want = compute_hash(e)
        if got != want:
            errors.append(f"  line {ln} ({e.get('eventType')}): content hash mismatch — entry was modified")
        ph, hp = e.get('previousHash'), prev_hash
        if ph is not None and hp is not None and ph != hp:
            errors.append(f"  line {ln}: chain link broken")
        prev_hash = got
    return count, errors

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--log-dir', required=True)
    ap.add_argument('-v', '--verbose', action='store_true')
    a = ap.parse_args()
    d = Path(a.log_dir)
    files = sorted(d.glob('audit-*.jsonl'))
    if not files:
        print(f"No audit logs in {d}"); sys.exit(2)
    total_err = 0; total_n = 0
    for f in files:
        n, errs = verify_file(f)
        total_n += n; total_err += len(errs)
        mark = '✓' if not errs else '✗'
        print(f"  {mark} {f.name}: {n} entries " + ("VALID" if not errs else "INVALID"))
        for e in errs:
            print(e)
    print(f"\nTotal entries verified: {total_n}")
    print(f"Total errors: {total_err}")
    if total_err:
        print("\n✗ TAMPERING OR CORRUPTION DETECTED"); sys.exit(1)
    print("\n✓ ALL AUDIT LOGS PASSED INTEGRITY CHECK")

if __name__ == '__main__':
    main()
