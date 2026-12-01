//// Helpers shared by the Iris validators.

use aiken/collection/list
use aiken/collection/pairs
use aiken/primitive/bytearray
use cardano/address.{Address, Credential, Script, VerificationKey}
use cardano/assets.{AssetName, PolicyId}
use cardano/transaction.{InlineDatum, Input, Output, Transaction}
use iris/types.{ChannelId, MessageDatum, NetworkDatum}

// Asset-name prefixes under the network policy.
pub const channel_prefix: ByteArray = "c"

pub const message_prefix: ByteArray = "m"

// Asset names under the gateway policy.
pub const plan_prefix: ByteArray = "p"

pub const credit_name: AssetName = "credit"

/// The channel id of an emitter: the 28-byte hash behind its credential.
pub fn channel_id(emitter: Credential) -> ChannelId {
  when emitter is {
    VerificationKey(hash) -> hash
    Script(hash) -> hash
  }
}

pub fn channel_nft(id: ChannelId) -> AssetName {
  bytearray.concat(channel_prefix, id)
}

pub fn message_token(id: ChannelId) -> AssetName {
  bytearray.concat(message_prefix, id)
}

pub fn plan_nft(plan_id: ByteArray) -> AssetName {
  bytearray.concat(plan_prefix, plan_id)
}

/// Is `credential` taking part in (authorizing) this transaction?
///
/// This replaces `msg.sender`. A key emitter has to sign. A script emitter
/// has to run, by any of:
///   - a zero-ADA withdrawal from its stake credential ("withdraw-zero"),
///   - minting or burning under its policy,
///   - spending one of its UTxOs.
///
/// NOTE: the emitter script's own logic decides *when* it agrees to run, so
/// an always-succeeding spend validator would let anyone broadcast for it.
pub fn is_authorized(tx: Transaction, credential: Credential) -> Bool {
  when credential is {
    VerificationKey(pkh) -> list.has(tx.extra_signatories, pkh)
    Script(hash) ->
      pairs.has_key(tx.withdrawals, credential) || list.has(
        assets.policies(tx.mint),
        hash,
      ) || list.any(
        tx.inputs,
        fn(input) { input.output.address.payment_credential == credential },
      )
  }
}

pub fn is_signed_by(tx: Transaction, pkh: ByteArray) -> Bool {
  list.has(tx.extra_signatories, pkh)
}

pub fn pays_to_script(output: Output, hash: ByteArray) -> Bool {
  output.address.payment_credential == Script(hash)
}

/// Total lovelace sent to a key-hash payment address.
pub fn lovelace_paid_to(outputs: List<Output>, pkh: ByteArray) -> Int {
  list.foldl(
    outputs,
    0,
    fn(output, total) {
      if output.address.payment_credential == VerificationKey(pkh) {
        total + assets.lovelace_of(output.value)
      } else {
        total
      }
    },
  )
}

/// The single input currently being spent at `own_ref`.
pub fn own_input(tx: Transaction, own_ref) -> Input {
  expect Some(input) = transaction.find_input(tx.inputs, own_ref)
  input
}

/// Exactly one output carrying `policy.name`; fails otherwise.
pub fn single_output_with(
  outputs: List<Output>,
  policy: PolicyId,
  name: AssetName,
) -> Output {
  expect [output] = list.filter(
    outputs,
    fn(o) { assets.quantity_of(o.value, policy, name) > 0 },
  )
  output
}

pub fn inline_network_datum(output: Output) -> NetworkDatum {
  expect InlineDatum(raw) = output.datum
  expect datum: NetworkDatum = raw
  datum
}

/// Find a genuine Iris message for `channel` that is visible to this
/// transaction, either:
///   - created by it (atomic delivery: emitter and listeners in one tx), or
///   - read as a reference input (mailbox delivery: listeners pull later).
///
/// A message is genuine when it sits at the network script address and
/// carries a message token of the network policy. The network policy only
/// mints that token during an authorized `Broadcast`, so the payload cannot
/// be forged. Reading via reference input means any number of listeners can
/// consume the same message concurrently, without contention.
pub fn find_message(
  tx: Transaction,
  network: PolicyId,
  channel: ChannelId,
) -> MessageDatum {
  let token = message_token(channel)
  let is_message = fn(o: Output) {
    pays_to_script(o, network) && assets.quantity_of(o.value, network, token) == 1
  }
  let candidates = list.concat(
    list.filter(tx.outputs, is_message),
    list.filter(list.map(tx.reference_inputs, fn(i) { i.output }), is_message),
  )
  expect [output] = candidates
  expect types.Message(message) = inline_network_datum(output)
  expect message.channel == channel
  message
}
