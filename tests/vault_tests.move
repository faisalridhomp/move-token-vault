#[test_only]
module move_token_vault::vault_tests;

use move_token_vault::vault::{Self, AdminCap, Vault};
use sui::coin::{Self, Coin};
use sui::sui::SUI;
use sui::test_scenario::{Self as ts, Scenario};

const ADMIN: address = @0xA;
const USER: address = @0xB;

/// Publish the package: ADMIN receives the AdminCap, Vault is shared.
fun setup(): Scenario {
    let mut scenario = ts::begin(ADMIN);
    vault::init_for_testing(scenario.ctx());
    scenario
}

#[test]
fun deposit_and_withdraw() {
    let mut scenario = setup();

    // USER deposits 1_000 MIST.
    scenario.next_tx(USER);
    {
        let mut vault = scenario.take_shared<Vault>();
        let coin = coin::mint_for_testing<SUI>(1_000, scenario.ctx());
        vault.deposit(coin, scenario.ctx());
        assert!(vault.balance() == 1_000);
        assert!(!vault.is_paused());
        ts::return_shared(vault);
    };

    // ADMIN withdraws 400 MIST; 600 remain.
    scenario.next_tx(ADMIN);
    {
        let cap = scenario.take_from_sender<AdminCap>();
        let mut vault = scenario.take_shared<Vault>();
        let coin = vault.withdraw(&cap, 400, scenario.ctx());
        assert!(coin.value() == 400);
        assert!(vault.balance() == 600);
        coin::burn_for_testing(coin);
        ts::return_shared(vault);
        scenario.return_to_sender(cap);
    };

    scenario.end();
}

#[test]
fun withdraw_to_recipient() {
    let mut scenario = setup();

    scenario.next_tx(ADMIN);
    {
        let cap = scenario.take_from_sender<AdminCap>();
        let mut vault = scenario.take_shared<Vault>();
        let coin = coin::mint_for_testing<SUI>(500, scenario.ctx());
        vault.deposit(coin, scenario.ctx());
        vault.withdraw_to(&cap, 500, USER, scenario.ctx());
        assert!(vault.balance() == 0);
        ts::return_shared(vault);
        scenario.return_to_sender(cap);
    };

    // USER received the 500 MIST coin.
    scenario.next_tx(USER);
    {
        let coin = scenario.take_from_sender<Coin<SUI>>();
        assert!(coin.value() == 500);
        coin::burn_for_testing(coin);
    };

    scenario.end();
}

#[test]
fun pause_toggle() {
    let mut scenario = setup();

    scenario.next_tx(ADMIN);
    {
        let cap = scenario.take_from_sender<AdminCap>();
        let mut vault = scenario.take_shared<Vault>();
        vault.set_paused(&cap, true);
        assert!(vault.is_paused());
        vault.set_paused(&cap, false);
        assert!(!vault.is_paused());
        ts::return_shared(vault);
        scenario.return_to_sender(cap);
    };

    scenario.end();
}

#[test, expected_failure]
fun deposit_while_paused_aborts() {
    let mut scenario = setup();

    scenario.next_tx(ADMIN);
    {
        let cap = scenario.take_from_sender<AdminCap>();
        let mut vault = scenario.take_shared<Vault>();
        vault.set_paused(&cap, true);
        ts::return_shared(vault);
        scenario.return_to_sender(cap);
    };

    // This deposit must abort with EPaused.
    scenario.next_tx(USER);
    {
        let mut vault = scenario.take_shared<Vault>();
        let coin = coin::mint_for_testing<SUI>(100, scenario.ctx());
        vault.deposit(coin, scenario.ctx());
        ts::return_shared(vault);
    };

    scenario.end();
}

#[test, expected_failure]
fun withdraw_more_than_balance_aborts() {
    let mut scenario = setup();

    // Vault is empty; withdrawing anything must abort with
    // EInsufficientBalance.
    scenario.next_tx(ADMIN);
    {
        let cap = scenario.take_from_sender<AdminCap>();
        let mut vault = scenario.take_shared<Vault>();
        let coin = vault.withdraw(&cap, 1, scenario.ctx());
        coin::burn_for_testing(coin);
        ts::return_shared(vault);
        scenario.return_to_sender(cap);
    };

    scenario.end();
}
