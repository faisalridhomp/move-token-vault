# move-token-vault

A minimal SUI vault package for the [Sui](https://sui.io) blockchain,
written in Move (edition `2024.beta`). Portfolio / learning project —
**not audited, not production-ready, do not put real funds in it.**

## What it does

- `Vault` — a shared object holding a `Balance<SUI>`.
- `AdminCap` — a capability object created at publish time and sent to
  the publisher. Whoever holds it can withdraw and pause/unpause.
  This is capability-based access control, the idiomatic Sui pattern:
  authority is an owned object, not an address check.
- `deposit(vault, coin)` — permissionless; anyone can deposit SUI.
- `withdraw(vault, cap, amount)` / `withdraw_to(vault, cap, amount, recipient)`
  — admin only (requires `&AdminCap`).
- `set_paused(vault, cap, bool)` — admin only. While paused, both
  deposits and withdrawals abort.
- Events: `Deposit`, `Withdraw`, `PauseToggled` (with vault ID,
  actor/recipient, and amount where applicable).
- Views: `balance(vault)` (in MIST) and `is_paused(vault)`.

## Trust model (read this)

This is a **custodial** design. There is no per-user accounting: the
`AdminCap` holder can withdraw the entire balance at any time, and
depositors have no on-chain claim. It demonstrates the capability
pattern, shared objects, `Balance`/`Coin` handling, events, and a
pause switch — it is not a trustless vault. A production design would
need per-user shares or receipts, withdrawal rights tied to deposits,
and an audit.

Scope limits, deliberately:

- SUI only (not generic over coin type `T`).
- No yield, fees, timelock, or multi-admin/multisig logic.
- `AdminCap` has `store`, so it can be transferred — losing it means
  losing admin control of the vault forever.

## Layout

```
Move.toml                  package manifest (Sui framework dependency)
sources/vault.move         the vault module
tests/vault_tests.move     test_scenario-based tests
```

## Build & test

Requires the [Sui CLI](https://docs.sui.io/guides/developer/getting-started/sui-install)
(`suiup install sui`):

```bash
sui move build
sui move test
```

Tests cover: deposit + partial withdraw, `withdraw_to` a recipient,
pause toggle, deposit-while-paused aborting, and over-withdrawal
aborting.

### Verification status

**Not yet verified locally.** The Sui toolchain was not installed in
the environment where this package was authored; an install attempt
via the official `suiup` installer timed out before the `sui` binary
finished downloading, so `sui move test` has not been run against
this code yet. The code follows Sui Move 2024 conventions, but treat
the first local `sui move build` / `sui move test` run as the real
check and fix anything the compiler flags before relying on it.

## License

MIT — see [LICENSE](LICENSE).
