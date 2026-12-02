abstract final class AppNavigation {
  static String profile(int id) => '/profile/$id';
  static String conversation(int id) => '/chats/$id';
  static const liveCall = '/call/live';

  /// A contact request by its public reference (`SR-XXXXXXXX`).
  static String supportRequest(String reference) =>
      '/contact-us/${Uri.encodeComponent(reference)}';
}
