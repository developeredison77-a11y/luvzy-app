/// Parts of the member's pages the backend says changed
/// (`member.page.updated` → `resources`). Each repository watches the ones
/// its screens show.
enum RealtimeResource {
  account('account'),
  profile('profile'),
  home('home'),
  explore('explore'),
  profiles('profiles'),
  favorites('favorites'),
  likes('likes'),
  presence('presence'),

  /// The server set the host offline after calls she declined or left unanswered.
  hostAutoOffline('host_auto_offline'),
  chat('chat'),
  calls('calls'),
  wallet('wallet'),
  earnings('earnings'),
  notifications('notifications'),
  stories('stories'),
  spotlight('spotlight'),
  referrals('referrals'),
  safety('safety'),
  support('support'),

  /// Maintenance, migration or version rules changed (public, not member
  /// specific).
  appStatus('app_status');

  const RealtimeResource(this.wireName);

  /// The name the backend sends.
  final String wireName;

  /// The resource for [name], or null for names this app version does not
  /// know (ignored).
  static RealtimeResource? fromWire(Object? name) {
    for (final resource in values) {
      if (resource.wireName == name) return resource;
    }
    return null;
  }
}
