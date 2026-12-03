abstract final class DriveIntentShims {
  static const String channelName = 'driveIntentChannel';

  // The listener stamps origin and frame, so targetOrigin is ignored.
  static String get parentPostMessageShim => '''
    window.parent = {
      postMessage: function(data) {
        $channelName.postMessage(typeof data === 'string' ? data : JSON.stringify(data));
      }
    };
    ''';
}
