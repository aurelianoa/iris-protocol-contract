# Iris on Cardano

A native [Aiken](https://aiken-lang.org) port of the Iris protocol: on-chain
channels where emitters broadcast messages to listener contracts, plus a
subscription gateway.

This is a redesign for Cardano's eUTXO model, not a line-by-line port: Cardano
scripts cannot call each other, so the network does not *push* messages to
listeners. Instead, a broadcast creates an authenticated **message UTxO**, and
listeners validate against it.

## Layout

```
lib/iris/
  types.ak        Datums and redeemers for every validator
  utils.ak        Emitter authorization, token names, message lookup
  listener.ak     `receive`: the generic part of any listener (port of Listener.sol)
  fixtures.ak     Test-only UTxO builders
validators/
  gateway.ak          Plans + subscription credits      (port of Gateway.sol)
  network.ak          Channels + messages, the antenna  (port of Iris.sol)
  payout_listener.ak  Example listener                  (port of ListenerTest.sol)
  item_emitter.ak     Example emitter                   (port of MintContract.sol)
```

## How the EVM concepts map

| EVM (`contracts/`) | Cardano (`cardano/`) |
|---|---|
| `Gateway.plans` mapping | Plan UTxO at the gateway address, marked by NFT `"p" ++ plan_id`, read as a reference input |
| `Gateway.usage` (`used` / `total`) | Fungible `credit` tokens in the subscriber's wallet: `Subscribe` mints them, `CreateChannel` burns one |
| `Gateway.withdraw` | Not needed: payment goes straight to the `treasury` key |
| `Iris.channels[emitter]` | Channel UTxO at the network address, marked by NFT `"c" ++ channel_id` |
| `msg.sender` | `utils.is_authorized`: a key emitter signs; a script emitter runs (withdraw-zero, mint, or spend) |
| `Iris.broadcast` | Spend the channel with `Broadcast`: `seq + 1`, mint one `"m" ++ channel_id` token into a message UTxO |
| `lazy = false` (revert if any listener reverts) | **Atomic**: every listener in `listeners` must be spent in the broadcast tx |
| `lazy = true` (try/catch) | **Mailbox**: listeners read the message later as a *reference input* |
| `EventLog` / `ListenLog` | Off-chain indexers watch for the message-token policy (Kupo, Oura, Blockfrost webhooks) |
| `Listener.lastMessages` | `ListenerDatum.last_seq` in the listener's state UTxO (replay protection) |
| `supportsIListenerInterface` | Convention: the listener uses `iris/listener.receive` and a `Listen` redeemer |

A channel id is the 28-byte hash of the emitter's credential (its script hash
or key hash).

## Lifecycle

1. **Admin** mints a plan NFT (`gateway` mint, `AdminMint`) into a plan UTxO at the gateway address.
2. **Subscriber** buys credits: `gateway` mint `Subscribe { plan_id, units }`, with the plan as a reference input and `price * units` paid to the treasury.
3. **Owner** creates a channel: `network` mint `CreateChannel`, which burns one credit (gateway `BurnOnly`). The emitter has to authorize it, and the channel starts closed.
4. **Owner** opens it: spend the channel with `SetStatus { active: True }` (also `SetLazy`, `SetListeners`, `CloseChannel`).
5. **Emitter** broadcasts: spend the channel with `Broadcast` and mint the message with `network` mint `Post`.
6. **Listeners** spend their state UTxO with `Listen`, either in the same transaction (atomic mode) or later, with the message as a reference input (mailbox mode).
7. After `expires_at`, the poster can **reclaim** the message's min-ADA (`Reclaim` + `NetworkBurn`).

## Security notes

- **The emitter must consent to its own channel.** In the EVM version, any
  subscriber could call `createChannel` with someone else's emitter address and
  reset it to inactive while attaching their own listeners. Here,
  `CreateChannel` requires the emitter to authorize the transaction.
- **Messages cannot be forged.** A listener only accepts a message that sits at
  the network address and holds the channel's message token. That token can
  only be minted while the channel is spent with `Broadcast` (checked through
  the transaction's redeemers), so a channel owner can't sneak one out with
  `SetStatus`. When a token leaves the network address, every unit of it must
  be burned (`burns_all`), so it can't come back later carrying a forged datum.
- **Emitter scripts decide when they run.** `is_authorized` treats "the script
  ran" as consent. An emitter whose spend validator always succeeds would let
  anyone broadcast in its name. `item_emitter` shows the pattern: its
  `withdraw` handler lets the owner manage the channel, but it refuses while a
  message is being minted.
- **Listeners guard against double satisfaction.** `listener.receive` requires
  exactly one of the listener's own inputs per transaction.

## Known limits and next steps

- **Throughput per channel:** each broadcast spends the channel UTxO, so a
  channel can carry only one broadcast per block (about 20s). To send several
  events at once, batch them into one message's `data`.
- **Atomic fan-out** is bounded by transaction size (16 KB) and execution
  budgets; use mailbox mode for many listeners. The `listeners` list in the
  datum grows linearly. For large sets, swap it for per-listener binding tokens.
- **Latency:** for sub-second, WebSocket-like delivery, run the same validators
  inside a **Hydra head**.
- **Closed channels fail the broadcast.** In the EVM version, broadcasting on a
  closed channel emits `ChannelNotActiveLog` and still succeeds. Here, the
  off-chain builder should leave the broadcast out instead.
- **Not done yet:** off-chain transaction builders (Lucid Evolution, Mesh or
  Blaze), a relayer that delivers mailbox messages to listeners, network
  versioning (`Gateway.registerNetwork`), and deployment scripts.

## Development

```bash
aiken check     # type-check + run the 37 unit tests
aiken build     # produce plutus.json (CIP-57 blueprint)
aiken fmt       # format
```

Validator parameters (applied at deployment, e.g. with `aiken blueprint apply`):

| Validator | Parameters |
|---|---|
| `gateway` | `admin: VerificationKeyHash`, `treasury: VerificationKeyHash` |
| `network` | `gateway_policy: PolicyId` |
| `payout_listener` | `network: PolicyId` |
| `item_emitter` | `network: PolicyId`, `owner: VerificationKeyHash` |
