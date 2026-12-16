/// How the owner of the shown delegated mailbox lets me send from it.
enum DelegateSendRight {
  /// My own mailbox, a server without the choice, or an owner my delegations do not list: the message goes out as the owner.
  asOwner,

  /// The server has not told yet.
  pending,

  /// The owner lets me send as them, and I may still choose to send on their behalf.
  choosable,

  /// Set by the owner, or not known: only on their behalf, which the server always accepts.
  onBehalfOnly,
}
