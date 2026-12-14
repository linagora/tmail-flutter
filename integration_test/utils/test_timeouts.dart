abstract final class TestTimeouts {
  static const Duration short = Duration(seconds: 15);
  static const Duration medium = Duration(seconds: 30);
  static const Duration long = Duration(seconds: 90);

  /// Patrol's Android automator drops any native request longer than 60 s.
  static const Duration native = Duration(seconds: 50);
}
