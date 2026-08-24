# Aether Ghost Engine — Public Demo

**See a financial protocol translation engine verify its own integrity — live, in under 3 minutes.**

This repository lets anyone reproduce Aether's two core guarantees on their own machine:

1. **Protocol translation** — SWIFT MT103 in → ACH NACHA structure out (and 30 more rails)
2. **Tamper-evident auditing** — every translation is hash-chained; forge an entry and the verifier catches it instantly

> Aether emits **JSON structure templates**, never executable network messages.
> Your existing gateway submits to the rail. Aether speaks the language; you send the wire.

---

## Quickstart (Linux x86_64)

Download the engine binary from [Releases](../../releases), then:

```bash
chmod +x aether-linux
bash demo.sh          # (or ./demo.sh once demo.sh is executable)
```

That's it. `demo.sh` starts the engine in evaluation mode (full function, 7 days,
no license needed), runs three translations across different rails, then
attempts to **forge history** into the audit log and watches the verifier catch it.

## What you will see

```
════════ AETHER INTEGRITY DEMO ════════
[1/4] Engine started ..................... healthy (evaluation mode)
[2/4] SWIFT → ACH ........................ MT103_STRUCTURE emitted
      FEDWIRE → SEPA ....... pacs.008 structure emitted
      ISO8583 → MASTERCARD . bitmap+DE fields emitted
[3/4] Audit trail ........................ 3 TRANSLATION events, chain VALID
[4/4] Forge test: editing entry #2 ....... verifier: INVALID ✗ CAUGHT
════════ If we can't fake the past, neither can anyone else ════════
```

## Why this matters

Financial middleware lives or dies on one question: *can you prove what happened?*

Aether writes every translation as a SHA-256 hash-chained event — each record
contains the fingerprint of the one before it. Rewrite anything and every
subsequent fingerprint breaks. The chain also survives restarts and calendar
rollovers: today's first record carries yesterday's final fingerprint.

- No outbound network calls — ever (air-gap friendly)
- No phone-home, no telemetry, no vendor dependency
- License enforcement is local graceful degradation only

## Repository layout

```
demo.sh              ← one-command end-to-end demonstration
samples/             ← ready-made translation payloads (SWIFT, FEDWIRE, ISO8583)
audit-verify.py      ← standalone hash-chain verifier (works on any Aether audit dir)
```

## Protocols supported (32)

| Family | Rails |
|---|---|
| Banking | SWIFT · ACH · FEDWIRE · RTGS · CHAPS · BACS · SIC · TARGET2 · FPS |
| Blockchain | Bitcoin · Ethereum · Ripple · Stellar · Polygon · Solana · Cardano · Algorand · Polkadot · Cosmos |
| Card networks | VisaNet · Mastercard |
| Consumer | PIX · Zelle · PayNow · FAST · Alipay · WeChat Pay |
| Markets/Messaging | ISO 20022 · ISO 8583 · FIX · XRT |

## License & trademark

The engine binary is proprietary (evaluation use via this demo). This repository's
scripts are MIT. "Aether Ghost Engine" is a product of Aether Infrastructure Ltd.

- Site: https://aetherghost.space
- Contact: commercial@aetherghost.space
