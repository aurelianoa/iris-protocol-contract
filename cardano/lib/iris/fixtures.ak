//// Test fixtures: fake hashes and UTxO builders used by the unit tests.
//// Nothing here is used by on-chain code.

use cardano/address.{Address, Script}
use cardano/assets
use cardano/transaction.{InlineDatum, Input, NoDatum, Output, OutputReference}
use iris/types.{ChannelDatum, ListenerDatum, MessageDatum, PlanDatum}
use iris/utils

// 28-byte hashes ----------------------------------------------------------

pub const admin_pkh =
  #"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

pub const treasury_pkh =
  #"7777777777777777777777777777777777777777777777777777777777"

pub const alice_pkh =
  #"a11ce00000000000000000000000000000000000000000000000000a"

pub const owner_pkh =
  #"0000000000000000000000000000000000000000000000000000000b"

pub const gateway_hash =
  #"9a7e000000000000000000000000000000000000000000000000000001"

pub const network_hash =
  #"1715000000000000000000000000000000000000000000000000000002"

pub const emitter_hash =
  #"e1000000000000000000000000000000000000000000000000000003"

pub const listener_hash =
  #"1100000000000000000000000000000000000000000000000000000004"

pub const listener2_hash =
  #"1100000000000000000000000000000000000000000000000000000005"

// Builders ----------------------------------------------------------------

pub fn oref(index: Int) -> OutputReference {
  OutputReference {
    transaction_id: #"0000000000000000000000000000000000000000000000000000000000000001",
    output_index: index,
  }
}

pub fn script_address(hash: ByteArray) -> Address {
  address.from_script(hash)
}

pub fn key_address(pkh: ByteArray) -> Address {
  address.from_verification_key(pkh)
}

pub fn plan_input(id: ByteArray, price: Int, qty: Int, active: Bool) -> Input {
  Input {
    output_reference: oref(90),
    output: Output {
      address: script_address(gateway_hash),
      value: assets.from_lovelace(2_000_000)
        |> assets.add(gateway_hash, utils.plan_nft(id), 1),
      datum: InlineDatum(PlanDatum { price, qty, active }),
      reference_script: None,
    },
  }
}

pub fn treasury_output(lovelace: Int) -> Output {
  Output {
    address: key_address(treasury_pkh),
    value: assets.from_lovelace(lovelace),
    datum: NoDatum,
    reference_script: None,
  }
}

pub fn pay_to(pkh: ByteArray, lovelace: Int) -> Output {
  Output {
    address: key_address(pkh),
    value: assets.from_lovelace(lovelace),
    datum: NoDatum,
    reference_script: None,
  }
}

/// A channel for the script emitter `emitter_hash`, owned by `owner_pkh`.
pub fn channel(active: Bool, lazy: Bool, seq: Int) -> ChannelDatum {
  ChannelDatum {
    id: emitter_hash,
    emitter: Script(emitter_hash),
    owner: owner_pkh,
    listeners: [listener_hash],
    active,
    lazy,
    seq,
  }
}

pub fn channel_output(datum: ChannelDatum) -> Output {
  Output {
    address: script_address(network_hash),
    value: assets.from_lovelace(2_000_000)
      |> assets.add(network_hash, utils.channel_nft(datum.id), 1),
    datum: InlineDatum(types.Channel(datum)),
    reference_script: None,
  }
}

pub fn channel_input(datum: ChannelDatum) -> Input {
  Input { output_reference: oref(0), output: channel_output(datum) }
}

pub fn message(seq: Int, event: ByteArray, data: Data) -> MessageDatum {
  MessageDatum {
    channel: emitter_hash,
    seq,
    event,
    data,
    reclaim_to: alice_pkh,
    expires_at: 1_000_000,
  }
}

pub fn message_output(datum: MessageDatum) -> Output {
  Output {
    address: script_address(network_hash),
    value: assets.from_lovelace(1_500_000)
      |> assets.add(network_hash, utils.message_token(datum.channel), 1),
    datum: InlineDatum(types.Message(datum)),
    reference_script: None,
  }
}

pub fn message_input(datum: MessageDatum) -> Input {
  Input { output_reference: oref(7), output: message_output(datum) }
}

/// An input spent from the emitter script: proves the emitter authorized
/// the transaction (see `utils.is_authorized`).
pub fn emitter_input() -> Input {
  Input {
    output_reference: oref(1),
    output: Output {
      address: script_address(emitter_hash),
      value: assets.from_lovelace(2_000_000),
      datum: NoDatum,
      reference_script: None,
    },
  }
}

pub fn listener_output(
  hash: ByteArray,
  datum: ListenerDatum,
  lovelace: Int,
) -> Output {
  Output {
    address: script_address(hash),
    value: assets.from_lovelace(lovelace),
    datum: InlineDatum(datum),
    reference_script: None,
  }
}

pub fn listener_input(
  hash: ByteArray,
  datum: ListenerDatum,
  lovelace: Int,
) -> Input {
  Input {
    output_reference: oref(5),
    output: listener_output(hash, datum, lovelace),
  }
}
