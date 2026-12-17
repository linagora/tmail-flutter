/// The server does not advertise `sendAsSupported`, so it would not know the `sendAs` property.
class DelegateSendAsNotSupportedException implements Exception {
  const DelegateSendAsNotSupportedException();
}
