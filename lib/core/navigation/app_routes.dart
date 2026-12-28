/// Every route path in the app, defined once. Modules build their routes
/// from these constants and navigate with them (`context.go(AppRoutes.x)`),
/// never with string literals.
abstract final class AppRoutes {
  // ---- Path parameters ----
  static const idParam = 'id';
  static const referenceParam = 'reference';

  // ---- Start ----
  /// Shown while the stored session is being checked.
  static const boot = '/boot';

  // ---- App status (version gate, maintenance, migration) ----
  static const maintenance = '/maintenance';
  static const appMigration = '/app-migration';
  static const appUpdate = '/app-update';

  // ---- Auth ----
  static const welcome = '/welcome';
  static const login = '/login';
  static const otp = '/login/otp';
  static const phoneLink = '/login/link';
  static const phoneLinkOtp = '/login/link/otp';
  static const register = '/register';
  static const setup = '/setup';
  static const verificationPending = '/verification-pending';
  static const accountDeactivated = '/account-deactivated';
  static const accountUnverified = '/account-unverified';
  static const confirmDateOfBirth = '/confirm-date-of-birth';
  static const ageRestricted = '/age-restricted';

  // ---- Legal (public; the website's paths) ----
  static const terms = '/terms';
  static const privacy = '/privacy-policy';
  static const guidelines = '/community-guidelines';
  static const childSafety = '/child-safety-standards';
  static const hostTerms = '/host-terms';

  /// The signed-in member's Terms and Guidelines prompt.
  static const memberTerms = '/member-terms';

  // ---- Home and discovery ----
  static const home = '/home';
  static const discover = '/discover';
  static const explore = '/explore';
  static const memberProfile = '/profile/:$idParam';
  static String memberProfileFor(Object id) => '/profile/$id';

  /// The same member profile as a full-screen page, for full-screen pages
  /// such as a chat conversation (a shell route would open underneath them).
  static const memberProfileFull = '/member/:$idParam';
  static String memberProfileFullFor(Object id) => '/member/$id';
  static const likes = '/likes';
  static const matches = '/matches';
  // W4 online
  static const online = '/online';

  // ---- Own profile ----
  static const myProfile = '/my-profile';
  static const editProfile = '/my-profile/edit';

  // ---- Chat ----
  static const chats = '/chats';
  static const thread = '/chats/:$idParam';
  static String threadFor(Object conversationId) => '/chats/$conversationId';

  // ---- Calls ----
  static const calls = '/calls';
  static const liveCall = '/call/live';

  /// Random Call matchmaking (`?type=audio|video`, default video).
  static const randomCall = '/call/random';

  // ---- Stories ----
  /// Literal story paths must be registered before [storyViewer].
  static const createStory = '/stories/new';
  static const myStories = '/stories/mine';
  static const storyViewer = '/stories/:$idParam';
  static String storyViewerFor(Object id) => '/stories/$id';
  static const storyComments = '/stories/:$idParam/comments';
  static String storyCommentsFor(Object storyId) =>
      '/stories/$storyId/comments';

  // ---- Wallet ----
  static const wallet = '/wallet';
  static const walletPurchase = '/wallet/purchase';

  // ---- Host ----
  static const earnings = '/earnings';
  static const withdraw = '/earnings/withdraw';
  static const payoutAccount = '/earnings/payout-account';
  static const ratings = '/ratings';
  static const hostPlans = '/host-plans';
  static const spotlight = '/spotlight';
  static const referrals = '/referrals';

  // ---- Notifications ----
  static const notifications = '/notifications';

  /// The branded permissions page (everything still off), opened once per
  /// login or registration on top of Home.
  static const permissionsPrompt = '/enable-permissions';

  // ---- Safety ----
  static const safety = '/safety';
  static const blocked = '/safety/blocked';
  static const deleteAccount = '/safety/delete-account';

  // ---- Support ----
  static const help = '/help';
  static const supportRequests = '/contact-us';

  /// Must be registered before [supportThread].
  static const newSupportRequest = '/contact-us/new';
  static const supportThread = '/contact-us/:$referenceParam';
  static String supportThreadFor(String reference) => '/contact-us/$reference';

  // ---- Settings ----
  static const settings = '/settings';
}
