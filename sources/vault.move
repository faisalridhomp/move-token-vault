/// A minimal SUI vault for the Sui blockchain.
///
/// Access control is capability-based: whoever holds the `AdminCap`
/// object can withdraw funds and toggle the pause flag. Deposits are
/// permissionless. The vault itself is a shared object holding a
/// `Balance<SUI>`.
///
/// Trust model: this is a custodial design. The `AdminCap` holder can
/// withdraw the entire balance, so depositors must trust the cap holder.
/// There is no per-user accounting, yield, or timelock.
module move_token_vault::vault;

use sui::balance::{Self, Balance};
use sui::coin::{Self, Coin};
use sui::event;
use sui::sui::SUI;

// === Errors ===

/// The vault is paused; deposits and withdrawals are blocked.
const EPaused: u64 = 0;
/// Withdrawal amount exceeds the vault balance.
const EInsufficientBalance: u64 = 1;
/// Amount must be greater than zero.
const EZeroAmount: u64 = 2;

// === Objects ===

/// Capability granting admin rights over the vault (withdraw, pause).
/// Transferred to the package publisher in `init`. It has `store`, so
/// the holder can transfer it to another address.
public struct AdminCap has key, store {
    id: UID,
}

/// Shared vault object holding SUI.
public struct Vault has key {
    id: UID,
    balance: Balance<SUI>,
    paused: bool,
}

// === Events ===

public struct Deposit has copy, drop {
    vault_id: ID,
    depositor: address,
    amount: u64,
}

public struct Withdraw has copy, drop {
    vault_id: ID,
    recipient: address,
    amount: u64,
}

public struct PauseToggled has copy, drop {
    vault_id: ID,
    paused: bool,
}

// === Init ===

/// Runs once when the package is published: creates the shared vault
/// and gives the `AdminCap` to the publisher.
fun init(ctx: &mut TxContext) {
    transfer::transfer(
        AdminCap { id: object::new(ctx) },
        ctx.sender(),
    );
    transfer::share_object(Vault {
        id: object::new(ctx),
        balance: balance::zero(),
        paused: false,
    });
}

// === Deposits ===

/// Deposit SUI into the vault. Permissionless; blocked while paused.
public fun deposit(vault: &mut Vault, coin: Coin<SUI>, ctx: &mut TxContext) {
    assert!(!vault.paused, EPaused);
    let amount = coin.value();
    assert!(amount > 0, EZeroAmount);

    vault.balance.join(coin.into_balance());

    event::emit(Deposit {
        vault_id: object::id(vault),
        depositor: ctx.sender(),
        amount,
    });
}

// === Withdrawals (admin only) ===

/// Withdraw `amount` MIST from the vault. Requires the `AdminCap`.
/// The returned coin belongs to the caller, who must transfer or
/// otherwise consume it in the same transaction.
public fun withdraw(
    vault: &mut Vault,
    _cap: &AdminCap,
    amount: u64,
    ctx: &mut TxContext,
): Coin<SUI> {
    assert!(!vault.paused, EPaused);
    assert!(amount > 0, EZeroAmount);
    assert!(vault.balance.value() >= amount, EInsufficientBalance);

    let coin = coin::from_balance(vault.balance.split(amount), ctx);

    event::emit(Withdraw {
        vault_id: object::id(vault),
        recipient: ctx.sender(),
        amount,
    });

    coin
}

/// Withdraw `amount` MIST and transfer it directly to `recipient`.
/// Requires the `AdminCap`.
public fun withdraw_to(
    vault: &mut Vault,
    cap: &AdminCap,
    amount: u64,
    recipient: address,
    ctx: &mut TxContext,
) {
    let coin = withdraw(vault, cap, amount, ctx);
    transfer::public_transfer(coin, recipient);
}

// === Pause (admin only) ===

/// Pause or unpause the vault. While paused, both deposits and
/// withdrawals abort with `EPaused`. Requires the `AdminCap`.
public fun set_paused(vault: &mut Vault, _cap: &AdminCap, paused: bool) {
    vault.paused = paused;
    event::emit(PauseToggled {
        vault_id: object::id(vault),
        paused,
    });
}

// === Views ===

/// Current vault balance in MIST (1 SUI = 1_000_000_000 MIST).
public fun balance(vault: &Vault): u64 {
    vault.balance.value()
}

/// Whether the vault is currently paused.
public fun is_paused(vault: &Vault): bool {
    vault.paused
}

// === Test helpers ===

#[test_only]
public fun init_for_testing(ctx: &mut TxContext) {
    init(ctx)
}
