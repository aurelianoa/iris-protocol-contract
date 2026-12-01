//// Example emitter. Port of `Mocks/NFTTest/MintContract.sol`.
////
//// A minting policy that broadcasts `tokenMinted` every time it mints: the
//// mint is only valid if the same transaction posts the matching Iris
//// message. Its channel id is its own policy id, and running the policy
//// is what authorizes the broadcast (it replaces `msg.sender`).
////
//// The same script also has a `withdraw` handler (stake credential with the
//// same hash) so the owner can authorize channel management, such as
//// `CreateChannel`, via a zero-ADA withdrawal, without minting anything.
//// It refuses to do so in a broadcast, so the owner cannot forge
//// `tokenMinted` events.

use aiken/collection/dict
use aiken/crypto.{VerificationKeyHash}
use cardano/address.{Credential, Script}
use cardano/assets.{PolicyId}
use cardano/transaction.{Transaction}
use iris/fixtures.{
  alice_pkh, emitter_hash, message, message_output, network_hash, owner_pkh,
}
use iris/types.{TokenMinted}
use iris/utils

pub const item_name = "ITEM"

pub type EmitterMint {
  Mint { receiver: VerificationKeyHash }
  Burn
}

validator item_emitter(network: PolicyId, owner: VerificationKeyHash) {
  mint(redeemer: EmitterMint, policy_id: PolicyId, tx: Transaction) {
    let minted = assets.tokens(tx.mint, policy_id)
    when redeemer is {
      Burn -> dict.foldl(minted, True, fn(_name, qty, ok) { ok && qty < 0 })
      Mint { receiver } -> {
        expect [Pair(name, qty)] = dict.to_pairs(minted)
        // The message must be *created* by this transaction (an output),
        // not an old one read as a reference input.
        let out = utils.single_output_with(
          tx.outputs,
          network,
          utils.message_token(policy_id),
        )
        expect types.Message(m) = utils.inline_network_datum(out)
        let payload: Data = TokenMinted { receiver, qty }
        and {
          name == item_name,
          qty > 0,
          m.channel == policy_id,
          m.event == "tokenMinted",
          m.data == payload,
        }
      }
    }
  }

  withdraw(_redeemer: Data, account: Credential, tx: Transaction) {
    expect Script(own_hash) = account
    and {
      utils.is_signed_by(tx, owner),
      assets.quantity_of(tx.mint, network, utils.message_token(own_hash)) == 0,
    }
  }

  else(_) {
    fail
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

fn mint_tx(qty: Int, announced: Int) -> Transaction {
  let msg = message(
    1,
    "tokenMinted",
    TokenMinted { receiver: alice_pkh, qty: announced },
  )
  Transaction {
    ..transaction.placeholder,
    outputs: [message_output(msg)],
    mint: assets.from_asset(emitter_hash, item_name, qty)
      |> assets.add(network_hash, utils.message_token(emitter_hash), 1),
  }
}

fn run_mint(tx: Transaction) {
  item_emitter.mint(
    network_hash,
    owner_pkh,
    Mint { receiver: alice_pkh },
    emitter_hash,
    tx,
  )
}

test mint_broadcasts_token_minted() {
  run_mint(mint_tx(3, 3))
}

test mint_fails_when_announcement_differs() fail {
  run_mint(mint_tx(3, 2))
}

test mint_fails_without_broadcast() fail {
  run_mint(Transaction { ..mint_tx(3, 3), outputs: [] })
}

test owner_withdraw_authorizes_management() {
  item_emitter.withdraw(
    network_hash,
    owner_pkh,
    "",
    Script(emitter_hash),
    Transaction { ..transaction.placeholder, extra_signatories: [owner_pkh] },
  )
}

test owner_withdraw_cannot_forge_broadcast() fail {
  item_emitter.withdraw(
    network_hash,
    owner_pkh,
    "",
    Script(emitter_hash),
    Transaction { ..mint_tx(3, 3), extra_signatories: [owner_pkh] },
  )
}
