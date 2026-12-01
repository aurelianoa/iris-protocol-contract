//// Shared on-chain types for the Iris protocol on Cardano.
////
//// Mapping from the EVM version:
////   - `Gateway.Plan`             -> `PlanDatum` (one UTxO per plan, marked by a plan NFT)
////   - `Gateway.usage`            -> fungible "credit" tokens held by the subscriber
////   - `Iris.ChannelStruct`       -> `ChannelDatum` (one UTxO per channel, marked by a channel NFT)
////   - `Iris.broadcast` payload   -> `MessageDatum` (one UTxO per message, marked by a message token)
////   - `Listener.lastMessages`    -> `ListenerDatum.last_seq` in the listener's own state UTxO

use aiken/crypto.{ScriptHash, VerificationKeyHash}
use cardano/address.{Credential}

// ---------------------------------------------------------------------------
// Gateway
// ---------------------------------------------------------------------------

/// Datum of a plan UTxO, locked at the gateway script and marked by the
/// plan NFT `plan_prefix ++ plan_id`.
pub type PlanDatum {
  /// Price in lovelace for one unit of the plan.
  price: Int,
  /// Number of channel credits granted per unit.
  qty: Int,
  active: Bool,
}

pub type GatewayMint {
  /// Buy `units` of a plan: mints `qty * units` credits, pays `price * units`
  /// lovelace to the treasury. Port of `Gateway.subscribe`.
  Subscribe { plan_id: ByteArray, units: Int }
  /// Anything signed by the admin: create plan NFTs, grant credits on behalf
  /// of a wallet (port of `subscribeOnBehalf`), etc.
  AdminMint
  /// Only burns. Used when credits are consumed by `CreateChannel`.
  BurnOnly
}

// ---------------------------------------------------------------------------
// Network (the "antenna")
// ---------------------------------------------------------------------------

/// A channel is identified by the 28-byte hash of its emitter credential
/// (a script hash or a public-key hash). This is the Cardano equivalent of
/// the emitter contract `address` used as the key of `Iris.channels`.
pub type ChannelId =
  ByteArray

pub type ChannelDatum {
  id: ChannelId,
  /// Who is allowed to broadcast on this channel.
  emitter: Credential,
  /// Who administers the channel (status, mode, listeners).
  owner: VerificationKeyHash,
  /// Listener scripts that must take part in every broadcast when the
  /// channel is NOT lazy (atomic, all-or-nothing delivery).
  listeners: List<ScriptHash>,
  active: Bool,
  /// `False` -> atomic delivery: every listener must be executed in the
  ///            broadcast transaction (like the non-lazy EVM loop that
  ///            reverts if any listener reverts).
  /// `True`  -> mailbox delivery: listeners pick the message up later, so a
  ///            failing listener never blocks the emitter (like try/catch).
  lazy: Bool,
  /// Sequence number of the last message broadcast on this channel.
  seq: Int,
}

/// A broadcast message. Port of `broadcast(eventIndex, data)`.
pub type MessageDatum {
  channel: ChannelId,
  seq: Int,
  event: ByteArray,
  /// Arbitrary payload; listeners `expect` it into their own type
  /// (the Cardano equivalent of `abi.decode`).
  data: Data,
  /// Who can reclaim the min-ADA locked with the message once it expires.
  reclaim_to: VerificationKeyHash,
  /// POSIX time (ms) after which the message can be reclaimed.
  expires_at: Int,
}

/// Everything locked at the network script address is one of these.
pub type NetworkDatum {
  Channel(ChannelDatum)
  Message(MessageDatum)
}

pub type NetworkMint {
  /// Burn one gateway credit and mint the channel NFT. Port of
  /// `Gateway.createChannel` + `Iris.setChannel`.
  CreateChannel {
    emitter: Credential,
    owner: VerificationKeyHash,
    listeners: List<ScriptHash>,
  }
  /// Mint message tokens for channels being broadcast in this transaction.
  Post
  /// Only burns (closing channels, reclaiming expired messages).
  NetworkBurn
}

pub type NetworkSpend {
  /// Port of `Iris.broadcast`, performed by the channel's emitter.
  Broadcast
  /// Port of `setChannelStatus`.
  SetStatus { active: Bool }
  /// Port of `setChannelLazyStatus`.
  SetLazy { lazy: Bool }
  /// Port of `addChannelListeners` / `removeChannelListener`.
  SetListeners { listeners: List<ScriptHash> }
  /// Burn the channel NFT and release the locked ADA to the owner.
  CloseChannel
  /// Burn an expired message token and recover its min-ADA.
  Reclaim
}

// ---------------------------------------------------------------------------
// Listeners
// ---------------------------------------------------------------------------

/// Minimal state a listener keeps per trusted channel. Port of the
/// `channels` + `lastMessages` mappings in `Listener.sol`.
pub type ListenerDatum {
  owner: VerificationKeyHash,
  channel: ChannelId,
  last_seq: Int,
}

// ---------------------------------------------------------------------------
// Example payloads (the `abi.encode(...)` tuples of the EVM mocks)
// ---------------------------------------------------------------------------

/// `purchaseMade` payload: pay `amount` lovelace to `receiver`.
pub type Purchase {
  receiver: VerificationKeyHash,
  amount: Int,
}

/// `tokenMinted` payload.
pub type TokenMinted {
  receiver: VerificationKeyHash,
  qty: Int,
}

pub type ListenerSpend {
  /// Process the next message from `channel`.
  Listen
  /// Owner-only escape hatch (withdraw funds, migrate state).
  Manage
}
