//// Network: the Iris "antenna". Port of `Iris.sol`.
////
//// Lives at a single script address holding two kinds of UTxO:
////   - Channel UTxOs: one per emitter, marked by the NFT `"c" ++ channel_id`.
////   - Message UTxOs: one per broadcast, marked by the token `"m" ++ channel_id`.
////
//// Cardano scripts cannot call each other, so `broadcast` does not push to
//// listeners. Instead the emitter spends its channel UTxO (bumping `seq`)
//// and mints a message token into a message UTxO. Listeners then validate
//// against that message:
////   - atomic (lazy = False): every registered listener must be executed in
////     the same transaction, which therefore succeeds or fails as a whole;
////   - mailbox (lazy = True): listeners read the message later as a
////     reference input, at their own pace, without blocking the emitter.

use aiken/collection/dict
use aiken/collection/list
use aiken/collection/pairs
use aiken/interval
use aiken/primitive/bytearray
use cardano/address.{Script}
use cardano/assets.{AssetName, PolicyId}
use cardano/transaction.{
  InlineDatum, Input, Output, OutputReference, Spend, Transaction,
}
use iris/fixtures.{
  alice_pkh, channel, channel_input, channel_output, emitter_hash, emitter_input,
  gateway_hash, listener_hash, message, message_input, message_output,
  network_hash, oref, owner_pkh,
}
use iris/types.{
  Broadcast, Channel, ChannelDatum, CloseChannel, CreateChannel, Message,
  NetworkBurn, NetworkDatum, NetworkMint, NetworkSpend, Post, Reclaim, SetLazy,
  SetListeners, SetStatus,
}
use iris/utils.{
  channel_id, channel_nft, credit_name, inline_network_datum, is_authorized,
  is_signed_by, message_prefix, message_token, own_input, pays_to_script,
  single_output_with,
}

validator network(gateway_policy: PolicyId) {
  mint(redeemer: NetworkMint, policy_id: PolicyId, tx: Transaction) {
    let minted = assets.tokens(tx.mint, policy_id)
    when redeemer is {
      CreateChannel { emitter, owner, listeners } -> {
        let id = channel_id(emitter)
        let nft = channel_nft(id)
        let output = single_output_with(tx.outputs, policy_id, nft)
        and {
          // Exactly one channel NFT is minted, nothing else.
          dict.to_pairs(minted) == [Pair(nft, 1)],
          // One subscription credit is consumed (Gateway.usage.used += 1).
          assets.quantity_of(tx.mint, gateway_policy, credit_name) == -1,
          // The emitter itself consents. This closes the hole in the EVM
          // version where any subscriber could register (and reset) another
          // project's emitter contract as their own channel.
          is_authorized(tx, emitter),
          is_signed_by(tx, owner),
          pays_to_script(output, policy_id),
          // Channels start closed, as in `Iris.setChannel`.
          output.datum == InlineDatum(
            Channel(
              ChannelDatum {
                id,
                emitter,
                owner,
                listeners,
                active: False,
                lazy: False,
                seq: 0,
              },
            ),
          ),
        }
      }

      // Every message token minted must belong to a channel that is being
      // spent with `Broadcast` in this transaction; the spend handler checks
      // the rest (emitter, status, sequence, payload, delivery mode).
      Post ->
        dict.foldl(
          minted,
          True,
          fn(name, qty, ok) {
            ok && qty == 1 && bytearray.starts_with(name, message_prefix) && is_broadcasting(
              tx,
              policy_id,
              bytearray.drop(name, 1),
            )
          },
        )

      NetworkBurn ->
        dict.foldl(minted, True, fn(_name, qty, ok) { ok && qty < 0 })
    }
  }

  spend(
    datum: Option<NetworkDatum>,
    redeemer: NetworkSpend,
    own_ref: OutputReference,
    tx: Transaction,
  ) {
    expect Some(datum) = datum
    let own = own_input(tx, own_ref)
    expect Script(own_hash) = own.output.address.payment_credential
    when datum is {
      Channel(c) ->
        when redeemer is {
          Broadcast -> broadcast(c, own, own_hash, tx)
          SetStatus { active } ->
            owner_update(c, ChannelDatum { ..c, active }, own, own_hash, tx)
          SetLazy { lazy } ->
            owner_update(c, ChannelDatum { ..c, lazy }, own, own_hash, tx)
          SetListeners { listeners } ->
            owner_update(c, ChannelDatum { ..c, listeners }, own, own_hash, tx)
          CloseChannel ->
            is_signed_by(tx, c.owner) && burns_all(
              tx,
              own_hash,
              channel_nft(c.id),
            )
          Reclaim -> False
        }

      Message(m) ->
        when redeemer is {
          Reclaim -> and {
              is_signed_by(tx, m.reclaim_to),
              interval.is_entirely_after(tx.validity_range, m.expires_at),
              burns_all(tx, own_hash, message_token(m.channel)),
            }
          _ -> False
        }
    }
  }

  else(_) {
    fail
  }
}

/// Port of `Iris.broadcast`.
fn broadcast(
  c: ChannelDatum,
  own: Input,
  own_hash: ByteArray,
  tx: Transaction,
) -> Bool {
  let seq = c.seq + 1
  let continuing = single_output_with(tx.outputs, own_hash, channel_nft(c.id))
  let message_out = single_output_with(
    tx.outputs,
    own_hash,
    message_token(c.id),
  )
  expect Message(m) = inline_network_datum(message_out)
  and {
    // NOTE: the EVM version silently skips a closed channel so the emitter's
    // own operation still succeeds. On Cardano the off-chain builder should
    // just leave the broadcast out of the transaction instead.
    c.active,
    channel_id(c.emitter) == c.id,
    is_authorized(tx, c.emitter),
    assets.quantity_of(tx.mint, own_hash, message_token(c.id)) == 1,
    is_same_channel(continuing, own, ChannelDatum { ..c, seq }),
    pays_to_script(message_out, own_hash),
    m.channel == c.id,
    m.seq == seq,
    // Atomic delivery: every registered listener runs in this transaction.
    c.lazy || list.all(
      c.listeners,
      fn(listener) {
        list.any(
          tx.inputs,
          fn(i) { i.output.address.payment_credential == Script(listener) },
        )
      },
    ),
  }
}

fn owner_update(
  c: ChannelDatum,
  new: ChannelDatum,
  own: Input,
  own_hash: ByteArray,
  tx: Transaction,
) -> Bool {
  let continuing = single_output_with(tx.outputs, own_hash, channel_nft(c.id))
  is_signed_by(tx, c.owner) && is_same_channel(continuing, own, new)
}

/// The channel UTxO goes back to the same address, with the same tokens and
/// the expected new datum.
fn is_same_channel(output: Output, own: Input, new: ChannelDatum) -> Bool {
  and {
    output.address == own.output.address,
    assets.without_lovelace(output.value) == assets.without_lovelace(
      own.output.value,
    ),
    output.datum == InlineDatum(Channel(new)),
  }
}

/// Is the channel `id` being spent with the `Broadcast` redeemer?
fn is_broadcasting(tx: Transaction, policy_id: PolicyId, id: ByteArray) -> Bool {
  let nft = channel_nft(id)
  list.any(
    tx.inputs,
    fn(i) {
      pays_to_script(i.output, policy_id) && assets.quantity_of(
        i.output.value,
        policy_id,
        nft,
      ) == 1 && when
        pairs.get_first(tx.redeemers, Spend(i.output_reference))
      is {
        Some(raw) -> {
          expect r: NetworkSpend = raw
          r == Broadcast
        }
        None -> False
      }
    },
  )
}

/// Every unit of `name` leaving the network address in this transaction is
/// burned. Prevents a token from escaping and later coming back with a
/// forged datum (double-satisfaction across several spent UTxOs).
fn burns_all(tx: Transaction, own_hash: ByteArray, name: AssetName) -> Bool {
  let spent = list.foldl(
    tx.inputs,
    0,
    fn(i, total) {
      if pays_to_script(i.output, own_hash) {
        total + assets.quantity_of(i.output.value, own_hash, name)
      } else {
        total
      }
    },
  )
  spent > 0 && assets.quantity_of(tx.mint, own_hash, name) == -spent
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

fn credit_burn() {
  assets.from_asset(gateway_hash, credit_name, -1)
}

fn create_tx(datum: ChannelDatum, burn_credit: Bool, emitter_signs: Bool) {
  let mint = assets.from_asset(network_hash, channel_nft(datum.id), 1)
    |> assets.merge(
        if burn_credit {
          credit_burn()
        } else {
          assets.zero
        },
      )
  Transaction {
    ..transaction.placeholder,
    inputs: if emitter_signs {
      [emitter_input()]
    } else {
      []
    },
    outputs: [channel_output(datum)],
    mint,
    extra_signatories: [owner_pkh],
  }
}

fn create_redeemer(datum: ChannelDatum) {
  CreateChannel {
    emitter: datum.emitter,
    owner: datum.owner,
    listeners: datum.listeners,
  }
}

test create_channel() {
  let c = channel(False, False, 0)
  network.mint(
    gateway_hash,
    create_redeemer(c),
    network_hash,
    create_tx(c, True, True),
  )
}

test create_channel_requires_a_credit() fail {
  let c = channel(False, False, 0)
  network.mint(
    gateway_hash,
    create_redeemer(c),
    network_hash,
    create_tx(c, False, True),
  )
}

test create_channel_requires_emitter_consent() fail {
  let c = channel(False, False, 0)
  network.mint(
    gateway_hash,
    create_redeemer(c),
    network_hash,
    create_tx(c, True, False),
  )
}

test create_channel_must_start_closed() fail {
  let c = channel(True, False, 0)
  network.mint(
    gateway_hash,
    create_redeemer(c),
    network_hash,
    create_tx(c, True, True),
  )
}

/// A broadcast of `purchaseMade` on a channel at `seq` 4.
fn broadcast_tx(
  c: ChannelDatum,
  message_seq: Int,
  extra_inputs: List<Input>,
) -> Transaction {
  let r: Data = Broadcast
  Transaction {
    ..transaction.placeholder,
    inputs: [channel_input(c), emitter_input(), ..extra_inputs],
    outputs: [
      channel_output(ChannelDatum { ..c, seq: c.seq + 1 }),
      message_output(message(message_seq, "purchaseMade", alice_pkh)),
    ],
    mint: assets.from_asset(network_hash, message_token(c.id), 1),
    redeemers: [Pair(Spend(oref(0)), r)],
  }
}

fn spend_channel(c: ChannelDatum, redeemer: NetworkSpend, tx: Transaction) {
  network.spend(gateway_hash, Some(Channel(c)), redeemer, oref(0), tx)
}

test broadcast_lazy() {
  let c = channel(True, True, 4)
  spend_channel(c, Broadcast, broadcast_tx(c, 5, []))
}

test broadcast_mints_message_token() {
  let c = channel(True, True, 4)
  network.mint(gateway_hash, Post, network_hash, broadcast_tx(c, 5, []))
}

test broadcast_fails_when_channel_closed() fail {
  let c = channel(False, True, 4)
  spend_channel(c, Broadcast, broadcast_tx(c, 5, []))
}

test broadcast_fails_on_wrong_sequence() fail {
  let c = channel(True, True, 4)
  spend_channel(c, Broadcast, broadcast_tx(c, 4, []))
}

test broadcast_fails_without_emitter() fail {
  let c = channel(True, True, 4)
  let tx = broadcast_tx(c, 5, [])
  spend_channel(c, Broadcast, Transaction { ..tx, inputs: [channel_input(c)] })
}

test atomic_broadcast_requires_listeners() fail {
  let c = channel(True, False, 4)
  spend_channel(c, Broadcast, broadcast_tx(c, 5, []))
}

test atomic_broadcast_with_listener() {
  let c = channel(True, False, 4)
  let listener = fixtures.listener_input(
    listener_hash,
    types.ListenerDatum { owner: owner_pkh, channel: c.id, last_seq: 4 },
    10_000_000,
  )
  spend_channel(c, Broadcast, broadcast_tx(c, 5, [listener]))
}

test owner_can_open_channel() {
  let c = channel(False, False, 0)
  spend_channel(
    c,
    SetStatus { active: True },
    Transaction {
      ..transaction.placeholder,
      inputs: [channel_input(c)],
      outputs: [channel_output(ChannelDatum { ..c, active: True })],
      extra_signatories: [owner_pkh],
    },
  )
}

test stranger_cannot_open_channel() fail {
  let c = channel(False, False, 0)
  spend_channel(
    c,
    SetStatus { active: True },
    Transaction {
      ..transaction.placeholder,
      inputs: [channel_input(c)],
      outputs: [channel_output(ChannelDatum { ..c, active: True })],
      extra_signatories: [alice_pkh],
    },
  )
}

test owner_cannot_forge_messages() fail {
  // The owner spends the channel with `SetStatus` (no emitter involved) and
  // tries to mint a message token alongside it.
  let c = channel(True, True, 4)
  let r: Data = SetStatus { active: True }
  network.mint(
    gateway_hash,
    Post,
    network_hash,
    Transaction {
      ..broadcast_tx(c, 5, []),
      redeemers: [Pair(Spend(oref(0)), r)],
    },
  )
}

fn reclaim_tx(burn: Int, after: Int) -> Transaction {
  Transaction {
    ..transaction.placeholder,
    inputs: [message_input(message(1, "x", ""))],
    mint: assets.from_asset(network_hash, message_token(emitter_hash), burn),
    extra_signatories: [alice_pkh],
    validity_range: interval.after(after),
  }
}

fn reclaim(tx: Transaction) {
  network.spend(
    gateway_hash,
    Some(Message(message(1, "x", ""))),
    Reclaim,
    oref(7),
    tx,
  )
}

test reclaim_expired_message() {
  reclaim(reclaim_tx(-1, 1_000_001))
}

test reclaim_fails_before_expiry() fail {
  reclaim(reclaim_tx(-1, 999_999))
}

test reclaim_must_burn_token() fail {
  reclaim(reclaim_tx(0, 1_000_001))
}
