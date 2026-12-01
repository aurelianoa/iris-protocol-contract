//// Example listener. Port of `Mocks/DefiTest/ListenerTest.sol`.
////
//// Holds ADA and, on a `purchaseMade` message from its trusted channel,
//// pays `amount` lovelace to `receiver`. Every other event is just marked
//// as processed.

use cardano/assets.{PolicyId}
use cardano/transaction.{OutputReference, Transaction}
use iris/fixtures.{
  alice_pkh, channel, channel_input, channel_output, emitter_hash, emitter_input,
  listener_hash, listener_input, listener_output, message, message_input,
  message_output, network_hash, oref, owner_pkh, pay_to,
}
use iris/listener
use iris/types.{
  ChannelDatum, Listen, ListenerDatum, ListenerSpend, Manage, MessageDatum,
  Purchase,
}
use iris/utils

validator payout_listener(network: PolicyId) {
  spend(
    datum: Option<ListenerDatum>,
    redeemer: ListenerSpend,
    own_ref: OutputReference,
    tx: Transaction,
  ) {
    expect Some(state) = datum
    when redeemer is {
      Manage -> utils.is_signed_by(tx, state.owner)
      Listen -> {
        let delivery = listener.receive(tx, network, state, own_ref)
        let spent = listener.spent_lovelace(delivery)
        if delivery.message.event == "purchaseMade" {
          expect Purchase { receiver, amount }: Purchase = delivery.message.data
          and {
            amount > 0,
            spent <= amount,
            utils.lovelace_paid_to(tx.outputs, receiver) >= amount,
          }
        } else {
          spent <= 0
        }
      }
    }
  }

  else(_) {
    fail
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

fn state(last_seq: Int) {
  ListenerDatum { owner: owner_pkh, channel: emitter_hash, last_seq }
}

fn purchase(seq: Int) -> MessageDatum {
  message(
    seq,
    "purchaseMade",
    Purchase { receiver: alice_pkh, amount: 3_000_000 },
  )
}

/// Mailbox delivery: the message is read as a reference input.
fn mailbox_tx(msg: MessageDatum, paid: Int, kept: Int) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [listener_input(listener_hash, state(4), 10_000_000)],
    reference_inputs: [message_input(msg)],
    outputs: [
      listener_output(listener_hash, state(msg.seq), kept),
      pay_to(alice_pkh, paid),
    ],
  }
}

fn listen(tx: Transaction) {
  payout_listener.spend(network_hash, Some(state(4)), Listen, oref(5), tx)
}

test mailbox_purchase_pays_receiver() {
  listen(mailbox_tx(purchase(5), 3_000_000, 7_000_000))
}

test mailbox_purchase_fails_when_overspending() fail {
  listen(mailbox_tx(purchase(5), 3_000_000, 6_000_000))
}

test mailbox_purchase_fails_when_receiver_underpaid() fail {
  listen(mailbox_tx(purchase(5), 2_000_000, 7_000_000))
}

test replayed_message_is_rejected() fail {
  listen(mailbox_tx(purchase(4), 3_000_000, 7_000_000))
}

test other_events_cannot_move_funds() fail {
  let msg = message(5, "tokenMinted", "")
  listen(mailbox_tx(msg, 3_000_000, 7_000_000))
}

test other_events_are_acknowledged() {
  let msg = message(5, "tokenMinted", "")
  listen(mailbox_tx(msg, 0, 10_000_000))
}

test forged_message_is_rejected() fail {
  // Same datum, but sitting at a random address instead of the network.
  let forged = transaction.Input {
    ..message_input(purchase(5)),
    output: transaction.Output {
      ..message_output(purchase(5)),
      address: fixtures.key_address(alice_pkh),
    },
  }
  listen(
    Transaction {
      ..mailbox_tx(purchase(5), 3_000_000, 7_000_000),
      reference_inputs: [forged],
    },
  )
}

/// Atomic delivery: emitter broadcast and listener run in one transaction.
test atomic_purchase_in_broadcast_tx() {
  let c = channel(True, False, 4)
  let msg = purchase(5)
  listen(
    Transaction {
      ..transaction.placeholder,
      inputs: [
        channel_input(c),
        emitter_input(),
        listener_input(listener_hash, state(4), 10_000_000),
      ],
      outputs: [
        channel_output(ChannelDatum { ..c, seq: 5 }),
        message_output(msg),
        listener_output(listener_hash, state(5), 7_000_000),
        pay_to(alice_pkh, 3_000_000),
      ],
      mint: assets.from_asset(network_hash, utils.message_token(c.id), 1),
    },
  )
}

test owner_can_manage() {
  payout_listener.spend(
    network_hash,
    Some(state(4)),
    Manage,
    oref(5),
    Transaction { ..transaction.placeholder, extra_signatories: [owner_pkh] },
  )
}
