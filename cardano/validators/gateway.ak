//// Gateway: subscription plans and channel credits.
////
//// Port of `Gateway.sol`. Instead of a global `usage` mapping, each
//// subscriber holds fungible `credit` tokens in their own wallet:
////   - `Subscribe` mints `plan.qty * units` credits against payment,
////   - the network burns one credit for every channel it creates.
//// Credits never touch shared state, so subscribers never contend.
////
//// One script, two purposes (same hash):
////   - mint:  plan NFTs and credits,
////   - spend: plan UTxOs (admin only), read by `Subscribe` as reference inputs.

use aiken/collection/dict
use aiken/collection/list
use aiken/crypto.{VerificationKeyHash}
use cardano/assets.{PolicyId}
use cardano/transaction.{InlineDatum, OutputReference, Transaction}
use iris/fixtures.{
  admin_pkh, alice_pkh, gateway_hash, plan_input, treasury_output, treasury_pkh,
}
use iris/types.{AdminMint, BurnOnly, GatewayMint, PlanDatum, Subscribe}
use iris/utils.{credit_name, is_signed_by, lovelace_paid_to, plan_nft}

validator gateway(admin: VerificationKeyHash, treasury: VerificationKeyHash) {
  mint(redeemer: GatewayMint, policy_id: PolicyId, tx: Transaction) {
    let minted = assets.tokens(tx.mint, policy_id)
    when redeemer is {
      AdminMint -> is_signed_by(tx, admin)

      BurnOnly -> dict.foldl(minted, True, fn(_name, qty, ok) { ok && qty < 0 })

      Subscribe { plan_id, units } -> {
        let plan = find_plan(tx.reference_inputs, policy_id, plan_id)
        and {
          units > 0,
          plan.active,
          // Only credits are minted, exactly the purchased amount.
          dict.to_pairs(minted) == [Pair(credit_name, plan.qty * units)],
          // Payment lands with the treasury (Gateway.sol kept it in the
          // contract and needed `withdraw`; here it goes straight out).
          lovelace_paid_to(tx.outputs, treasury) >= plan.price * units,
        }
      }
    }
  }

  /// Plan UTxOs can only be moved, updated or retired by the admin.
  /// Port of `updatePlanPrice`, `updatePlanChannelsQty`, `updatePlanStatus`.
  spend(
    _datum: Option<PlanDatum>,
    _redeemer: Data,
    _own_ref: OutputReference,
    tx: Transaction,
  ) {
    is_signed_by(tx, admin)
  }

  else(_) {
    fail
  }
}

/// The plan is a reference input at the gateway address holding the plan NFT.
fn find_plan(
  reference_inputs: List<transaction.Input>,
  policy_id: PolicyId,
  plan_id: ByteArray,
) -> PlanDatum {
  let nft = plan_nft(plan_id)
  expect Some(input) = list.find(
    reference_inputs,
    fn(i) {
      utils.pays_to_script(i.output, policy_id) && assets.quantity_of(
        i.output.value,
        policy_id,
        nft,
      ) == 1
    },
  )
  expect InlineDatum(raw) = input.output.datum
  expect plan: PlanDatum = raw
  plan
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

fn subscribe_tx(credits: Int, paid: Int, active: Bool) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    reference_inputs: [plan_input("basic", 10_000_000, 3, active)],
    outputs: [treasury_output(paid)],
    mint: assets.from_asset(gateway_hash, credit_name, credits),
  }
}

test subscribe_mints_credits() {
  gateway.mint(
    admin_pkh,
    treasury_pkh,
    Subscribe { plan_id: "basic", units: 2 },
    gateway_hash,
    subscribe_tx(6, 20_000_000, True),
  )
}

test subscribe_fails_when_underpaid() fail {
  gateway.mint(
    admin_pkh,
    treasury_pkh,
    Subscribe { plan_id: "basic", units: 2 },
    gateway_hash,
    subscribe_tx(6, 19_999_999, True),
  )
}

test subscribe_fails_when_minting_extra_credits() fail {
  gateway.mint(
    admin_pkh,
    treasury_pkh,
    Subscribe { plan_id: "basic", units: 2 },
    gateway_hash,
    subscribe_tx(7, 20_000_000, True),
  )
}

test subscribe_fails_on_inactive_plan() fail {
  gateway.mint(
    admin_pkh,
    treasury_pkh,
    Subscribe { plan_id: "basic", units: 1 },
    gateway_hash,
    subscribe_tx(3, 10_000_000, False),
  )
}

test admin_mint_requires_admin_signature() fail {
  gateway.mint(
    admin_pkh,
    treasury_pkh,
    AdminMint,
    gateway_hash,
    Transaction {
      ..transaction.placeholder,
      extra_signatories: [alice_pkh],
      mint: assets.from_asset(gateway_hash, credit_name, 100),
    },
  )
}

test burn_only_rejects_minting() fail {
  gateway.mint(
    admin_pkh,
    treasury_pkh,
    BurnOnly,
    gateway_hash,
    Transaction {
      ..transaction.placeholder,
      mint: assets.from_asset(gateway_hash, credit_name, 1),
    },
  )
}
