abstract final class AppNavigation {
  static String profile(int id) => '/profile/$id';
  static String conversation(int id) => '/chats/$id';
  static String callPreview(int id) => '/call/$id';
}
