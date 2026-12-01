//// Building blocks for listener validators. Port of `Listener.sol`.
////
//// A listener keeps one state UTxO per trusted channel (`ListenerDatum`).
//// Processing a message means spending that UTxO with `Listen` and putting
//// it back with `last_seq` bumped, which gives replay protection (the EVM
//// `lastMessages` mapping) for free.
////
//// The message itself is found with `utils.find_message`, so the same
//// listener works for both delivery modes:
////   - atomic: the message UTxO is an output of this very transaction,
////   - mailbox: the message UTxO is a reference input.

use aiken/collection/list
use cardano/address.{Script}
use cardano/assets.{PolicyId}
use cardano/transaction.{
  InlineDatum, Input, Output, OutputReference, Transaction,
}
use iris/types.{ListenerDatum, MessageDatum}
use iris/utils

/// Everything a listener validator needs to apply its own logic.
pub type Delivery {
  state: ListenerDatum,
  message: MessageDatum,
  own: Input,
  continuing: Output,
}

/// Validate the generic part of a `Listen`:
///   - a genuine message from the trusted channel is visible to the tx,
///   - it is newer than the last one processed (no replays),
///   - the listener's state goes back to its own address with `last_seq`
///     set to the message's `seq`,
///   - only one UTxO of this listener is spent (no double satisfaction).
///
/// Messages may be skipped (e.g. one was reclaimed before being read); use
/// `message.seq == state.last_seq + 1` in your validator if you need strict
/// in-order, exactly-once delivery.
pub fn receive(
  tx: Transaction,
  network: PolicyId,
  state: ListenerDatum,
  own_ref: OutputReference,
) -> Delivery {
  let own = utils.own_input(tx, own_ref)
  let own_address = own.output.address
  expect Script(own_hash) = own_address.payment_credential
  let message = utils.find_message(tx, network, state.channel)
  expect message.seq > state.last_seq
  expect [_] = list.filter(
    tx.inputs,
    fn(i) { i.output.address.payment_credential == Script(own_hash) },
  )
  expect [continuing] = list.filter(
    tx.outputs,
    fn(o) { o.address == own_address },
  )
  expect
    continuing.datum == InlineDatum(
      ListenerDatum { ..state, last_seq: message.seq },
    )
  Delivery { state, message, own, continuing }
}

/// Lovelace that left the listener's state UTxO in this delivery.
pub fn spent_lovelace(delivery: Delivery) -> Int {
  assets.lovelace_of(delivery.own.output.value) - assets.lovelace_of(
    delivery.continuing.value,
  )
}
