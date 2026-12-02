abstract final class AppRoutes {
  static const boot = '/boot';
  static const welcome = '/welcome';
  static const login = '/login';
  static const register = '/register';
  static const setup = '/setup';
  static const home = '/home';
  static const discover = '/discover';
  static const explore = '/explore';
  static const detail = '/profile/:id';
  static const likes = '/likes';
  static const matches = '/matches';
  static const chats = '/chats';
  static const thread = '/chats/:id';
  static const calls = '/calls';
  static const liveCall = '/call/live';
  static const lounge = '/lounge';
  static const earnings = '/earnings';
  static const wallet = '/wallet';
  static const notifications = '/notifications';
  static const profile = '/my-profile';
  static const editProfile = '/my-profile/edit';
  static const settings = '/settings';
  static const safety = '/safety';
  static const help = '/help';
  static const contactUs = '/contact-us';
  static const newSupportRequest = '/contact-us/new';
  static const supportRequest = '/contact-us/:reference';

  /// Public documents (the website's paths); readable before signing in.
  static const terms = '/terms';
  static const privacy = '/privacy-policy';
  static const guidelines = '/community-guidelines';
}
