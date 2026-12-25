import '../core/composition/app_module.dart';
import 'app_status/app_status_module.dart';
import 'auth/auth_module.dart';
import 'calls/calls_module.dart';
import 'chat/chat_module.dart';
import 'developer_options/developer_options_module.dart';
import 'discovery/discovery_module.dart';
import 'earnings/earnings_module.dart';
import 'home/home_module.dart';
import 'host_plans/host_plans_module.dart';
import 'legal/legal_module.dart';
import 'notification_permission/notification_permission_module.dart';
import 'notifications/notifications_module.dart';
import 'profile/profile_module.dart';
import 'ratings/ratings_module.dart';
import 'referrals/referrals_module.dart';
import 'safety/safety_module.dart';
import 'settings/settings_module.dart';
import 'shell/shell_module.dart';
import 'spotlight/spotlight_module.dart';
import 'stories/stories_module.dart';
import 'support/support_module.dart';
import 'wallet/wallet_module.dart';

/// Every feature module, in order. Registration, routes, root providers,
/// app wrappers (first = outermost) and redirects (first non-null wins)
/// follow this order.
const List<AppModule> appModules = [
  // Outermost: its popup sits above every other wrapper (the incoming-call
  // ring included) and the router.
  DeveloperOptionsModule(),
  // First: a maintenance, migration or update block wins over every redirect.
  AppStatusModule(),
  AuthModule(),
  LegalModule(),
  ProfileModule(),
  DiscoveryModule(),
  ChatModule(),
  CallsModule(),
  StoriesModule(),
  HomeModule(),
  WalletModule(),
  EarningsModule(),
  RatingsModule(),
  HostPlansModule(),
  SpotlightModule(),
  ReferralsModule(),
  NotificationsModule(),
  NotificationPermissionModule(),
  SafetyModule(),
  SupportModule(),
  SettingsModule(),
  ShellModule(),
];
