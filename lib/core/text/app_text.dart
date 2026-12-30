// ignore: unused_import
import 'package:intl/intl.dart' as intl;

// ignore_for_file: type=lint

/// Readable English copy and its typed formatting methods.
class AppText {
  const AppText();

  String get localeName => 'en';

  String get authEyebrowConnectionStartsHere => 'Your conversations start here';

  String get authFieldEmail => 'Email address';

  String get authFieldEmailRequired => 'Please enter your email address.';

  String get authFieldMobile => 'Mobile number';

  String get authFieldMobilePlaceholder => '10-digit mobile number';

  String get authFieldPassword => 'Current account password';

  String get authFieldPasswordRequired => 'Please enter your password.';

  String get authIntroTitleLink => 'Link your mobile number';

  String get authIntroTitleVerify => 'Verify your mobile number';

  String get authLinkBack => 'Back to phone sign in';

  String get authLoginCreateAccountLink => 'New to LUVZY? Create an account';

  String get authLoginEyebrowDefault => 'Welcome back';

  String get authLoginEyebrowOtp => 'Secure sign-in';

  String get authLoginEyebrowRegistration => 'Secure registration';

  String get authLoginSecureMessage =>
      'Sign in with a verified mobile number and one-time code.';

  String get authLoginSecureTitle => 'Secure account access';

  String get authLoginSubtitleDefault =>
      'Sign in securely with your mobile number.';

  String get authLoginSubtitleLink =>
      'Verify your existing account once to use mobile sign-in.';

  String authLoginSubtitleOtp(Object phone) {
    return 'Enter the 6-digit code for $phone.';
  }

  String get authLoginSubtitleRegistration =>
      'Verify your number first. If it is new to LUVZY, you will continue to profile setup.';

  String get authLoginTitleOtp => 'Enter verification code';

  String get authLoginVerifyAndLink => 'Verify and link number';

  String get authOtpChangeNumber => 'Change number';

  String authOtpDigitLabel(int position) {
    return 'Digit $position of 6';
  }

  String get authOtpIncomplete => 'Enter all 6 digits of the code.';

  String get authPendingAutoCheck => 'We check again every 15 seconds.';

  String get authPendingCheckNow => 'Check now';

  String get authPendingChecking => 'Checking…';

  String get authPendingDeleteMessage =>
      'Close your account and hide your profile from other members.';

  String get authPendingDeleteTitle => 'Delete account';

  String get authPendingEyebrow => 'Profile review';

  String get authPendingGuidelinesMessage =>
      'How we keep LUVZY respectful and safe.';

  String get authPendingGuidelinesTitle => 'Community Guidelines';

  String get authPendingHelpMessage =>
      'Answers about calls, coins, earnings and more.';

  String authPendingIntro(String name) {
    return 'Hi $name, thanks for joining LUVZY. Our team is checking your profile to keep LUVZY safe and genuine.';
  }

  String authPendingLastChecked(String time) {
    return 'Last checked at $time';
  }

  String get authPendingStatus => 'Waiting for verification';

  String get authPendingSupportMessage =>
      'Questions about your verification? Message our team.';

  String get authPendingSupportTitle => 'Contact support';

  String get authPendingTermsAction => 'Review the Host Terms';

  String get authPendingTermsMessage =>
      'Read and accept the Host Terms, then our team reviews your profile.';

  String get authPendingTermsTitle => 'Accept the Host Terms';

  String get authPendingTitle => 'Your profile is being verified';

  String get authPendingWhileYouWait => 'While you wait';

  String get authLockedEyebrow => 'Account status';

  String get authLockedNeedHelp => 'Need help?';

  String get authLockedDeactivatedTitle => 'Your account has been deactivated';

  String authLockedDeactivatedIntro(String name) {
    return 'Hi $name, your LUVZY account is deactivated, so Home, Explore, chats and calls are paused. If you think this is a mistake, or you closed your account and want it back, contact our team.';
  }

  String get authLockedDeactivatedStatus => 'Account deactivated';

  String get authLockedUnverifiedTitle => 'Your account is no longer verified';

  String authLockedUnverifiedIntro(String name) {
    return 'Hi $name, the LUVZY team removed the verification from your account, so member features are paused. Contact our team to find out why and what to do next.';
  }

  String get authLockedUnverifiedStatus => 'Account no longer verified';

  String get authLockedAutoOpen =>
      'LUVZY opens by itself as soon as your account is active again.';

  String get authLockedContactTitle => 'Talk to our team';

  String get authLockedContactMessage =>
      'Message the LUVZY team for an explanation or to get your account back.';

  String get authLockedContactAction => 'Contact us';

  String get authLockedSupportMessage =>
      'See your conversations with our team.';

  String get authSetupDobChoose => 'Choose date';

  String get authSetupEyebrow => 'Your profile';

  String get authSetupInterestArt => 'Art';

  String get authSetupInterestBooks => 'Books';

  String get authSetupInterestCoffee => 'Coffee';

  String get authSetupInterestFitness => 'Fitness';

  String get authSetupInterestFood => 'Food';

  String get authSetupInterestMusic => 'Music';

  String get authSetupInterestTravel => 'Travel';

  String get authSetupInterests => 'Choose your interests';

  String get authSetupIntroHint => 'What makes you, you?';

  String get authSetupIntroLabel => 'A short introduction';

  String get authSetupSkip => 'Skip for now';

  String get authSetupStart => 'Start discovering';

  String get authSetupSubtitle =>
      'Add a little about yourself, then start discovering.';

  String get authSetupTitle => 'Make it yours.';

  String get authSignOutButton => 'Sign out';

  String get authSigningOut => 'Signing out…';

  String get authSubmitSendCode => 'Send verification code';

  String get authSubmitVerifySignIn => 'Verify and sign in';

  String get authSwitchHaveAccount => 'Already have an account?';

  String get authWelcomeFooter =>
      'For adults 18+ · A private, respectful space to connect';

  String get authWelcomeGetStarted => 'Get started';

  String get authWelcomeSubtitle =>
      'Talk with people who share your interests. Starting a chat is easy.';

  String get authWelcomeTagline => 'Chat · Call · Connect';

  String get authWelcomeTitle => 'Find your kind of conversation.';

  String callsCoinsCharged(Object coins) {
    return '-$coins coins';
  }

  String callsCoinsEarned(Object amount) {
    return '+₹$amount';
  }

  String get callsCoinsFree => 'Free';

  String get callsConfirmBillingFree => 'This call is free.';

  String callsConfirmBillingName(Object name) {
    return 'Calls are charged per started minute at $name\'s rate.';
  }

  String callsConfirmBillingNameBalance(Object balance, Object name) {
    return 'Calls are charged per started minute at $name\'s rate · Available: $balance coins.';
  }

  String get callsConfirmBillingRandom =>
      'You will be matched with an available host. Calls are charged per started minute at the host\'s rate.';

  String callsConfirmBillingRandomBalance(Object balance) {
    return 'You will be matched with an available host. Calls are charged per started minute at the host\'s rate · Available: $balance coins.';
  }

  String callsConfirmBillingRate(Object rate) {
    return 'First minute: $rate coins. Later minutes are charged at the start of each minute.';
  }

  String callsConfirmBillingRateBalance(Object balance, Object rate) {
    return 'First minute: $rate coins · Available: $balance coins. Later minutes are charged at the start of each minute.';
  }

  String callsConfirmBodyAudio(Object person) {
    return '$person will be called live. Your microphone starts when the call connects.';
  }

  String get callsConfirmBodyRandom =>
      'You will be connected live with someone who is online now.';

  String callsConfirmBodyVideo(Object person) {
    return '$person will be called live. Your microphone and camera start when the call connects.';
  }

  String get callsConfirmEyebrowAudio => 'AUDIO CALL';

  String get callsConfirmEyebrowVideo => 'VIDEO CALL';

  String get callsConfirmStart => 'Start call';

  String callsConfirmTitleNamed(Object name) {
    return 'Call $name?';
  }

  String get callsConfirmTitleRandom => 'Start a random call?';

  String get callsEndBalanceRanOut =>
      'Call ended because your coin balance ran out.';

  String get callsEndConnectionLost =>
      'Call ended because the connection was lost.';

  String callsEndDeclined(Object name) {
    return '$name declined the call.';
  }

  String get callsEndEndedByBalance => 'The call ended.';

  String get callsEndFailed => 'The call could not be connected.';

  String get callsEndGeneric => 'Call ended.';

  String get callsEndAdminEnded => 'This call was ended by LUVZY support.';

  String callsEndPeerEnded(Object name) {
    return '$name ended the call.';
  }

  String callsEndPeerUnavailable(Object name) {
    return '$name is not available right now.';
  }

  String get callsEndNotConnected => 'This call could not be connected.';

  String get callsErrorConnectFailed =>
      'The call could not connect. Check your connection and try again.';

  String get callsErrorSessionExpired => 'Your session expired.';

  String callsDurationHours(Object hours, Object minutes) {
    return '${hours}h ${minutes}m';
  }

  String callsDurationMinutes(Object minutes, Object seconds) {
    return '${minutes}m ${seconds}s';
  }

  String callsDurationSeconds(Object seconds) {
    return '${seconds}s';
  }

  String get callsFilterAll => 'All';

  String get callsFilterIncoming => 'Incoming';

  String get callsFilterMissed => 'Missed';

  String get callsFilterOutgoing => 'Outgoing';

  String callsFlowNotEnoughBalance(Object balance) {
    return 'You need more coins for the first minute and have $balance. Buy a coin pack?';
  }

  String callsFlowNotEnoughBoth(Object balance, Object coins) {
    return 'You need $coins coins for the first minute and have $balance. Buy a coin pack?';
  }

  String callsFlowNotEnoughCoins(Object coins) {
    return 'You need $coins coins for the first minute. Buy a coin pack?';
  }

  String get callsFlowNotEnoughTitle => 'Not enough coins';

  String get callsFlowNotEnoughUnknown =>
      'You need more coins for the first minute. Buy a coin pack?';

  String get callsFlowOpenSettings => 'Open settings';

  String get callsFlowPermissionTitle => 'Permission needed';

  String get callsFlowViewPacks => 'View coin packs';

  String callsHistoryLine(Object kind, Object summary) {
    return '$kind · $summary';
  }

  String callsCallAgainAudio(Object name) {
    return 'Call $name again';
  }

  String callsCallAgainVideo(Object name) {
    return 'Video call $name again';
  }

  String callsCallMenuTooltip(Object name) {
    return 'Call $name';
  }

  String get callsReportAction => 'Report';

  String get callsBlockAction => 'Block';

  String get callsIncomingAcceptSemantic => 'Accept call';

  String callsIncomingBodyAudio(Object name) {
    return '$name is calling you on LUVZY. Your microphone starts when you accept.';
  }

  String callsIncomingBodyVideo(Object name) {
    return '$name is calling you on LUVZY. Your microphone and camera start when you accept.';
  }

  String get callsIncomingDeclineSemantic => 'Decline call';

  String get callsIncomingEyebrowAudio => 'INCOMING AUDIO CALL';

  String get callsIncomingEyebrowVideo => 'INCOMING VIDEO CALL';

  String get callsKindIncoming => 'incoming';

  String get callsKindMissed => 'missed';

  String get callsKindOutgoing => 'outgoing';

  String get callsListActivityHeading => 'Call activity';

  String get callsListEyebrow => 'VIDEO LOUNGE';

  String get callsListFind => 'Find';

  String get callsListHistoryEmptyMessage =>
      'Calls you make or receive will be listed here.';

  String get callsListHistoryEmptyTitle => 'No calls to show';

  String get callsListHistoryUnavailable => 'Call activity unavailable';

  String get callsListLiveMessage =>
      'Calls use your microphone, plus the camera for video. Coins are charged for each started minute once a call is answered.';

  String get callsListLiveTitle => 'Live calls';

  String get callsListRandomEyebrow => 'TALK TO SOMEONE NEW';

  String get callsListRandomSubtitle => 'Random host · video call';

  String get callsListRandomTitle => 'Random video calls';

  String get callsListReceiveEyebrow => 'STAY ONLINE';

  String get callsListReceiveMessage =>
      'Members call you directly. Stay online and keep the app open to receive incoming calls.';

  String get callsListReceiveTitle => 'Receive calls';

  String get callsAlertsNotificationsMessage =>
      "Turn on call alerts so you don't miss calls when LUVZY is closed.";

  String get callsAlertsFullScreenMessage =>
      'Allow full-screen call alerts to see calls on your lock screen.';

  String get callsAlertsTurnOn => 'Turn on';

  String get callsAlertsOpenSettings => 'Allow';

  String get callsAlertsExplainEyebrow => 'CALL ALERTS';

  String get callsAlertsExplainTitle => 'Never miss a call';

  String get callsAlertsExplainMessage =>
      'Calls ring like a phone call, even when LUVZY is closed or your phone is locked. To do that, LUVZY needs your permission to show notifications.';

  String get callsAlertsExplainContinue => 'Continue';

  String get callsAlertsExplainLater => 'Not now';

  String get callsAlertsBatteryMessage =>
      'Let LUVZY run in the background so calls ring reliably.';

  String get callsAlertsBatteryDismiss => 'Dismiss';

  String get callsChecklistTitle => 'Get calls reliably';

  String get callsChecklistNotifications =>
      'Allow notifications so calls can ring';

  String get callsChecklistFullScreen =>
      'Allow the call screen on the lock screen';

  String get callsChecklistBattery =>
      'Let LUVZY run in the background: Battery > Unrestricted';

  String get callsChecklistSamsung =>
      'Samsung: Settings > Battery > Background usage limits. Remove LUVZY from Sleeping and Deep sleeping apps, or add it to Never sleeping apps. Names can differ by phone.';

  String get callsChecklistPowerSave =>
      'Battery Saver is on. It can delay calls.';

  String get callsChecklistMayMiss =>
      'Calls can still be missed if the phone limits LUVZY in the background.';

  String get callsChecklistAllow => 'Allow';

  String get callsChecklistOpenBattery => 'Open battery settings';

  String get callsChecklistDone => 'Done';

  String get presenceRingDeviceRequiredNoDevice =>
      'This phone is not ready for calls yet. Check your connection and try again.';

  String get presenceRingDeviceRequiredNotifications =>
      'Allow notifications to go online. Calls ring through notifications.';

  String get presenceRingDeviceRequiredChannel =>
      'Turn on the Incoming calls notification category to go online.';

  String get presenceCheckSetup => 'Check call setup';

  String get permissionsPromptEyebrow => 'Get set up';

  String get permissionsPromptTitle => 'Get the most out of LUVZY';

  String get permissionsPromptSubtitle =>
      'A few permissions are off. Turn them on so nothing gets in the way.';

  String get permissionsPromptAllow => 'Allow';

  String get notificationPromptOpenSettings => 'Open settings';

  String get permissionsPromptNotNow => 'Not now';

  String get permissionsPromptFootnote =>
      'You can change these any time in your phone settings.';

  String get permissionsPromptToastAllOn => 'All set. Thank you!';

  String get permissionNotificationsTitle => 'Notifications';

  String get permissionNotificationsBody =>
      'Messages, incoming calls, offers and account updates.';

  String get permissionFullScreenTitle => 'Full-screen incoming calls';

  String get permissionFullScreenBody =>
      'Let calls ring over your lock screen so you never miss one.';

  String get permissionCameraTitle => 'Camera';

  String get permissionCameraBody => 'Show your face in video calls.';

  String get permissionMicrophoneTitle => 'Microphone';

  String get permissionMicrophoneBody => 'Let others hear you in calls.';

  String get permissionNearbyTitle => 'Nearby devices';

  String get permissionNearbyBody => 'Use your Bluetooth headset during calls.';

  String get permissionPipTitle => 'Picture-in-picture';

  String get permissionPipBody =>
      'Keep a call on screen while you use other apps.';

  String get notificationSettingsTitle => 'Phone notifications';

  String get notificationSettingsOn =>
      'On. You will get messages, calls and offers.';

  String get notificationSettingsOff =>
      'Off. Turn on to get messages, incoming calls and offers.';

  String get notificationSettingsBlocked =>
      'Blocked in your phone settings. Open them to turn notifications on.';

  String get notificationSettingsTurnOn => 'Turn on';

  String get notificationSettingsManage => 'Manage';

  String get callsListSubtitle => 'Your live calls and recent call activity.';

  String get callsLiveAddCoins => 'Add coins';

  String callsLiveAge(Object age) {
    return 'Age $age';
  }

  String get callsLiveAudioInProgress => 'Audio call in progress';

  String get callsLiveCameraOffSemantic => 'Turn camera off';

  String get callsLiveCameraOnSemantic => 'Turn camera on';

  String get callsLiveChipConnecting => 'CONNECTING';

  String get callsLiveChipEnding => 'ENDING';

  String get callsLiveChipLive => 'LIVE';

  String get callsLiveChipReconnecting => 'RECONNECTING';

  String get callsLiveChipRinging => 'RINGING';

  String callsLiveCoinLineBalance(Object balance, Object rate) {
    return '$balance coins left · $rate/min';
  }

  String callsLiveCoinLineEarned(Object amount) {
    return 'Earned ₹$amount so far';
  }

  String get callsLiveCoinLineFree => 'Free call';

  String get callsLiveCoinLineInProgress => 'Call in progress';

  String callsLiveConnectingTo(Object name) {
    return 'Connecting to $name';
  }

  String get callsLiveDuration => 'Call duration';

  String get callsLiveFlip => 'Flip';

  String get callsLiveFlipSemantic => 'Switch camera';

  String get callsLiveFooterConnectingAudio =>
      'Getting your microphone ready for the call.';

  String get callsLiveFooterConnectingVideo =>
      'Getting your microphone and camera ready for the call.';

  String callsLiveFooterLiveAudio(Object name) {
    return 'Your microphone is shared with $name while this call is live.';
  }

  String callsLiveFooterLiveVideo(Object name) {
    return 'Your microphone and camera are shared with $name while this call is live.';
  }

  String get callsLiveFooterRinging =>
      'The other person hears you once they answer.';

  String get callsLiveFooterRingingPaid =>
      'Coins are charged only after the call is answered.';

  String callsLiveJoining(Object name) {
    return 'Joining the call with $name';
  }

  String callsLiveLowSeconds(Object seconds) {
    return 'Your next minute cannot be paid. The call ends in ${seconds}s unless you add coins.';
  }

  String get callsLiveLowUnknown =>
      'Your balance may not cover the next minute. Add coins to keep talking.';

  String get callsTimeWarningTitle => 'Call ending soon';

  String callsTimeWarningCountdown(Object mmss) {
    return 'Call ends in about $mmss. Tap to buy coins.';
  }

  String get callsTimeWarningAlert2m =>
      '2 minutes of call time left. Buy coins to keep talking.';

  String get callsTimeWarningAlert1m =>
      '1 minute of call time left. Buy coins to keep talking.';

  String get callsTimeWarningAlert30s =>
      '30 seconds left. The call will end when your coins run out.';

  String get callsTimeWarningBuyCoins => 'Buy coins';

  String get callsGiftButton => 'Gift';

  String get callsGiftAskButton => 'Ask gift';

  String get callsGiftButtonSemantic => 'Send a gift';

  String get callsGiftAskButtonSemantic => 'Ask for a gift';

  String callsGiftButtonUnavailable(Object label, Object reason) {
    return '$label, unavailable: $reason';
  }

  String get callsGiftUnavailableNoCoins => 'Not enough coins to send a gift';

  String get callsGiftUnavailableWaiting =>
      'Waiting for a reply to your request';

  String get callsGiftUnavailableCooldown =>
      'Wait a moment before asking again';

  String get callsGiftUnavailable => 'Gifts are not available right now';

  /// [max] is null when an older server did not send the limit.
  String callsGiftCallCapReached(int? max) {
    if (max == null) return "This call has reached its gift limit.";
    return "This call has reached its limit of $max gifts.";
  }

  String get callsGiftSendTitle => 'Send a gift';

  String callsGiftSendSubtitle(Object name) {
    return 'Pick a gift for $name. It reaches them right away.';
  }

  String callsGiftBalance(Object balance) {
    return 'Your balance: $balance coins';
  }

  String callsGiftCoins(Object coins) {
    return '$coins coins';
  }

  String callsGiftTileSemantic(Object name, Object coins) {
    return '$name, $coins coins';
  }

  String callsGiftTileSemanticOff(Object name, Object coins) {
    return '$name, $coins coins, not available';
  }

  String callsGiftMaxNote(Object max) {
    return 'You can send gifts up to $max coins right now.';
  }

  String get callsGiftCatalogLoading => 'Loading gifts';

  String get callsGiftCatalogFailed => 'The gifts could not be loaded.';

  String get callsGiftCatalogRetry => 'Try again';

  String get callsGiftCatalogEmpty => 'No gifts are available right now.';

  String callsGiftButtonUnavailableShort(Object label) {
    return '$label, unavailable';
  }

  String callsGiftTimePreview(Object minutes) {
    return 'Call time after gift: about $minutes min';
  }

  String callsGiftKeepReserve(Object reserve) {
    return 'We keep $reserve coins on your balance so your call can go on.';
  }

  String callsGiftSendAction(Object name, Object coins) {
    return 'Send $name · $coins coins';
  }

  String get callsGiftSendActionEmpty => 'Send gift';

  String get callsGiftAskTitle => 'Ask for a gift';

  String callsGiftAskSubtitle(Object name) {
    return '$name decides whether to send it. You will not see their balance.';
  }

  String callsGiftAskAction(Object name) {
    return 'Ask for $name';
  }

  String get callsGiftAskActionEmpty => 'Ask for a gift';

  String callsGiftCooldown(Object seconds) {
    return 'You can ask again in ${seconds}s';
  }

  String callsGiftRequestTitle(Object name, Object gift) {
    return '$name asked for a $gift';
  }

  String callsGiftRequestExpires(Object time) {
    return 'Expires in $time';
  }

  String get callsGiftCardSend => 'Send';

  String get callsGiftArmingHint => 'Available in a moment';

  String get callsGiftDecline => 'Decline';

  String callsGiftRequestMaxHint(Object max) {
    return 'You can send up to $max coins';
  }

  String callsGiftPendingTitle(Object name, Object gift) {
    return 'Waiting for $name… $gift';
  }

  String get callsGiftCancel => 'Cancel';

  String get callsGiftCancelSemantic => 'Cancel your gift request';

  String callsGiftSent(Object coins) {
    return 'Gift sent: $coins coins';
  }

  String callsGiftSentNamed(Object gift) {
    return 'You sent a $gift';
  }

  String callsGiftReceived(Object coins) {
    return 'You received $coins coins';
  }

  String callsGiftReceivedEarned(Object coins, Object amount) {
    return 'You received $coins coins. Earned ₹$amount so far';
  }

  String callsGiftReceivedNamed(Object name, Object gift) {
    return '$name sent you a $gift';
  }

  String callsGiftReceivedNamedEarned(Object name, Object gift, Object amount) {
    return '$name sent you a $gift. Earned ₹$amount so far';
  }

  String callsGiftAsks(Object name, Object gift) {
    return '$name asks for a $gift';
  }

  String callsGiftDeclined(Object name) {
    return '$name declined your request';
  }

  String get callsGiftRequested => 'Gift request sent.';

  String get callsGiftYouDeclined => 'Gift request declined.';

  String get callsGiftCancelled => 'Gift request cancelled.';

  String get callsGiftExpired => 'Your request expired';

  String get callsGiftFailed =>
      'The gift could not be completed. Please try again.';

  String get earningsActivityTypeGift => 'Call gift';

  String get callsLiveMic => 'Mic';

  String get callsLiveMicMuted => 'Muted';

  String get callsLiveMuteSemantic => 'Mute microphone';

  String get callsLiveOtherPerson => 'the other person';

  String get callsLivePreviewSemantic =>
      'Your camera preview. Drag to move it.';

  String callsLiveRatePerMinute(Object rate) {
    return '$rate coins/min';
  }

  String get callsLiveRestoring => 'Trying to restore the connection';

  String callsLiveTitleAudio(Object name) {
    return '$name · Audio call';
  }

  String callsLiveTitleVideo(Object name) {
    return '$name · Video call';
  }

  String get callsLiveUnmuteSemantic => 'Unmute microphone';

  String get callsLiveControlCameraFailed =>
      'The camera could not be switched. Try again.';

  String get callsLiveControlFlipFailed =>
      'The camera could not be flipped. Try again.';

  String get callsLiveControlMicFailed =>
      'The microphone could not be switched. Try again.';

  String get callsLiveControlSpeakerFailed =>
      'The speaker could not be switched. Try again.';

  String callsLivePeerCameraOff(Object name) {
    return '$name turned the camera off';
  }

  String callsLivePeerMuted(Object name) {
    return '$name is muted';
  }

  String get callsLiveWaitingAnswer => 'Waiting for them to answer';

  String get callsLiveWaitingVideo => 'Waiting for video…';

  String get callsMemberFallback => 'LUVZY member';

  String get callsPermissionAudioBlocked =>
      'Microphone access is turned off. Enable it in Settings to make calls.';

  String get callsPermissionAudioNeeded =>
      'Microphone access is needed for calls.';

  String get callsPermissionVideoBlocked =>
      'Microphone and camera access are turned off. Enable them in Settings to make video calls.';

  String get callsPermissionVideoNeeded =>
      'Microphone and camera access are needed for video calls.';

  String get callsPipEnded => 'Call ended';

  String get callsPipMinimizeSemantic => 'Minimize call';

  String get callsPipRinging => 'Ringing…';

  String get callsScreenAccept => 'Accept';

  String get callsScreenCamera => 'Camera';

  String get callsScreenCameraOff => 'Camera off';

  String get callsScreenDecline => 'Decline';

  String get callsScreenEndCall => 'End call';

  String callsScreenHeadingCalling(Object name) {
    return 'Calling $name…';
  }

  String callsScreenIncomingAudio(Object name) {
    return 'Incoming audio call from $name';
  }

  String callsScreenIncomingVideo(Object name) {
    return 'Incoming video call from $name';
  }

  String get callsScreenLowBalance => 'Low balance';

  String get callsScreenSpeaker => 'Speaker';

  String get callsScreenSpeakerOff => 'Speaker off';

  String get callsScreenSpeakerOn => 'Speaker on';

  String get callsScreenStatusConnecting => 'Connecting…';

  String get callsScreenStatusReconnecting => 'Reconnecting…';

  String get callsSessionAlreadyOnCall => 'You are already on a call.';

  String get callsSessionCancelledMine => 'The call was cancelled.';

  String get callsSessionEndedByPeerLeft => 'The other person left the call.';

  String callsSessionNoAnswerMessage(Object name) {
    return '$name did not answer.';
  }

  String get callsSummaryCancelled => 'Cancelled';

  String get callsSummaryDeclined => 'Declined';

  String get callsSummaryInProgress => 'In progress';

  String callsSummaryMinutes(Object minutes) {
    return '$minutes min';
  }

  String callsRandomConnectingIn(int seconds) {
    return seconds == 1
        ? 'Connecting in 1 second...'
        : 'Connecting in $seconds seconds...';
  }

  String get callsSummaryNoAnswer => 'No answer';

  String get callsSummaryNotConnected => 'Not connected';

  String callsTimeHoursAgo(int hours) {
    return hours == 1 ? '1 hour ago' : '$hours hours ago';
  }

  String get callsTimeJustNow => 'Just now';

  String callsTimeMinutesAgo(int minutes) {
    return '$minutes min ago';
  }

  String callsTimeToday(Object time) {
    return 'Today, $time';
  }

  String callsTimeYesterday(Object time) {
    return 'Yesterday, $time';
  }

  String callsSummarySeconds(Object seconds) {
    return '${seconds}s';
  }

  String get callsUnavailableMessage =>
      'Calling is not available right now. Please try again later.';

  String get callsUnavailableTitle => 'Calls unavailable';

  String chatAllowancePackage(Object coins, Object messages) {
    return '$coins coins per $messages messages';
  }

  String get chatBannerAddCoins => 'Add coins';

  String get chatBannerBuying => 'Buying…';

  String chatBannerRechargeMessage(
    Object messages,
    Object coins,
    Object balance,
    Object name,
  ) {
    return 'You can send $messages more messages to $name. Your pack is charged $coins coins when its last message is sent, and you have $balance. Add coins to keep chatting.';
  }

  String chatBannerRechargeNowMessage(
    Object coins,
    Object balance,
    Object name,
  ) {
    return 'Your next message to $name completes your pack and charges $coins coins. You have $balance. Add coins to send it.';
  }

  String get chatBannerRechargeTitle => 'Add coins to keep chatting';

  String get chatBannerPausedTitle => 'Coin spending is paused';

  String get chatBannerPausedMessage =>
      'Coin spending is paused on your account while a payment is reviewed, so a message pack cannot be completed right now. Please contact support.';

  String get chatBannerContinue => 'Continue chatting';

  String chatBannerGetMessages(Object messages) {
    return 'Get $messages messages';
  }

  String chatBannerLimitMessage(Object name) {
    return 'You have used every message available with $name.';
  }

  String get chatBannerLimitTitle => 'Message limit reached';

  String chatBannerLowMessage(int count, Object name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Only $count messages left with $name.',
      one: 'Only $count message left with $name.',
    );
    return '$_temp0';
  }

  String get chatBannerLowTitle => 'Running low on messages';

  String chatBannerOfferMessage(
    Object balance,
    Object coins,
    Object messages,
    Object name,
  ) {
    return 'Get $messages more messages with $name for $coins coins. You have $balance coins.';
  }

  String chatBannerShortMessage(
    Object balance,
    Object coins,
    Object messages,
    Object name,
  ) {
    return '$messages more messages cost $coins coins and you have $balance. Add coins to keep chatting with $name.';
  }

  String get chatBlockBlocking => 'Blocking…';

  String get chatBlockConfirmDefault => 'Block';

  String get chatBlockConfirmEverywhere => 'Block on LUVZY';

  String get chatBlockConfirmMessages => 'Block messages';

  String chatBlockDoneEverywhere(Object name) {
    return '$name is blocked on LUVZY. They can\'t see your profile or contact you. Unblock anytime in the Safety center.';
  }

  String chatBlockDoneMessages(Object name) {
    return 'You blocked messages from $name. They can\'t message you, and you can\'t message them.';
  }

  String chatBlockEverywhereBody(Object name) {
    return '$name can\'t see your profile, stories or activity, and can\'t message, call or find you on LUVZY. You won\'t see theirs either.';
  }

  String get chatBlockEverywhereTitle => 'Block on LUVZY';

  String chatBlockMessagesBody(Object name) {
    return '$name can\'t send you messages and you can\'t message them. You can still see each other\'s profiles.';
  }

  String get chatBlockMessagesTitle => 'Block messages only';

  String get chatBlockOptionsLabel => 'How far to block';

  String chatBlockTitle(Object name) {
    return 'Block $name';
  }

  String chatBlockedByMe(Object name) {
    return 'You blocked messages from $name.';
  }

  String get chatBlockedByThem => 'You can\'t send messages in this chat.';

  String get chatOffByThem => 'Chat is turned off. You can read past messages.';

  String get chatOffByMe =>
      'You turned chat off. Turn it on in Settings to send messages.';

  String get chatOffOpenSettings => 'Open Settings';

  String get chatBlockedUnblock => 'Unblock';

  String get chatBlockedUnblocking => 'Unblocking…';

  String get chatEmptySayHello => 'Say hello';

  String chatExtensionAdded(Object messages) {
    return '$messages messages added.';
  }

  String chatExtensionBalanceAfter(Object coins) {
    return 'You will have $coins coins left.';
  }

  String get chatExtensionConfirm => 'Buy messages';

  String chatExtensionMessage(Object coins, Object messages, Object name) {
    return 'Spend $coins coins for $messages more messages with $name?';
  }

  String get chatExtensionTitle => 'Get more messages?';

  String get chatListEmptyMessage =>
      'Open a profile and tap Message to start a conversation.';

  String get chatListEmptyTitle => 'No conversations yet';

  String get chatListFilterAll => 'All';

  String get chatListFilterUnread => 'Unread';

  String chatListFilterUnreadCount(int count) {
    return 'Unread ($count)';
  }

  String chatListLatestMine(Object message) {
    return 'You: $message';
  }

  String get chatListNoUnread => 'You have no unread messages.';

  String get chatListSearchEmptyMessage => 'Try another name.';

  String get chatListSearchEmptyTitle => 'No conversations found';

  String get chatListSearchHint => 'Search conversations';

  String get chatListUnavailableTitle => 'Messages unavailable';

  String chatListUnread(Object count) {
    return '$count unread';
  }

  String get chatScreenEyebrow => 'YOUR CONVERSATIONS';

  String get chatScreenSubtitle => 'Talk through things that matter.';

  String get chatScreenTitle => 'Messages';

  String get chatThreadAllConversations => 'All conversations';

  String get chatThreadAudioCall => 'Audio call';

  String get chatThreadConversation => 'Conversation';
  String get chatDeletedMember => 'Deleted member';
  String get chatMessageRemoved => 'Message removed';
  String get chatThreadDeletedMemberNote =>
      'This member deleted their account. You can no longer send messages.';

  String get chatThreadEmptyMessage =>
      'Send a message to start the conversation.';

  String get chatThreadInputHint => 'Write a message…';

  String get chatThreadLimitReached => 'Not enough coins';

  String get chatThreadLimitUnavailable => 'Messaging unavailable';

  String chatThreadMenuBlock(Object name) {
    return 'Block $name';
  }

  String get chatThreadMenuReport => 'Report';

  String get chatThreadMenuTooltip => 'More options';

  String get chatThreadMenuUnblock => 'Unblock messages';

  String chatThreadMessagesLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages left',
      one: '$count message left',
    );
    return '$_temp0';
  }

  String get chatThreadSafetyNote =>
      'For your safety, don\'t share phone numbers, email addresses, social handles or links.';

  String get chatThreadSend => 'Send message';

  String get chatThreadUnavailableTitle => 'Conversation unavailable';

  String get chatThreadVideoCall => 'Video call';

  String get chatThreadViewProfile => 'View profile';

  String get chatTickDelivered => 'Delivered';

  String get chatTickRead => 'Read';

  String get chatTickSent => 'Sent';

  String chatUnblockDone(Object name) {
    return 'You unblocked messages from $name. You can message each other again.';
  }

  String get commonActionBack => 'Back';

  String get commonBackExitHint => 'Press back again to exit';

  String get commonBackBusy => 'Please wait until this finishes';

  String get callsBackEndTitle => 'End this call?';

  String get callsBackEndMessage =>
      'Going back would leave the call. End it only if you are done.';

  String callsDockWindowSemantic(Object name) =>
      'Ongoing call with $name. Tap to return to the call.';

  String get callsDockTapToReturn => 'Tap to return';

  String get callsDockMute => 'Mute microphone';

  String get callsDockUnmute => 'Unmute microphone';

  String get callsDockGiftRequest => 'Gift request waiting';

  String get callsVideoSwapSemantic => 'Switch videos';

  String get callsDockMinimizeBlockedByAppStatus =>
      'You can go back to the app after this call ends.';

  String get callsDockEndConfirmMessage =>
      'This ends the call for both of you.';

  String get callsDockCameraOn => 'Camera on';

  String get callsDockCameraOnSemantic => 'Your camera is on';

  String get presenceLockedInCallHint =>
      "You're on a call. You can change your status after the call ends.";

  String get presenceLockedInCallToast =>
      "You're on a call. You can change your status after the call ends.";

  String get signOutInCallToast => 'End your call first.';

  String get callsBackOnHomeInCallToast =>
      'Your call is still on. Tap the call window to return.';

  String get commonActionCancel => 'Cancel';

  String get commonDiscardTitle => 'Discard changes?';

  String get commonDiscardMessage => 'What you entered will be lost.';

  String get commonDiscardConfirm => 'Discard';

  String get commonActionClose => 'Close';

  String get commonActionRetry => 'Retry';

  String commonAvatarPhotoOf(Object name) {
    return 'Photo of $name';
  }

  String get commonContinue => 'Continue';

  String commonDocumentSection(Object number) {
    return 'Section $number';
  }

  String get commonLoading => 'Loading…';

  String get commonNavCalls => 'Calls';

  String get commonNavChats => 'Chats';

  String get commonNavDiscover => 'Discover';

  String get commonNavEarnings => 'Earnings';

  String get commonNavExplorePeople => 'Explore people';

  String get commonNavHelpFaq => 'Help & FAQ';

  String get commonNavHome => 'Home';

  String get commonNavMatches => 'Connections';

  String get commonNavMyProfile => 'My profile';

  String get commonNavNotifications => 'Notifications';

  String get commonNavPreferences => 'Preferences';

  String get commonNavSafetyCenter => 'Safety center';

  String get commonNavSettings => 'Settings';

  String get commonPleaseWait => 'Please wait…';

  String get commonPresenceOffline => 'Offline';

  String get commonToastPresenceOffline => 'You are offline now.';

  String get commonToastPresenceOnline => 'You are online now.';

  String get commonToastAutoOffline =>
      "You didn't answer calls from several members in a row, so we set you offline. Go online again when you're ready to take calls.";

  String get commonPresenceOnline => 'Online';
  String get presenceConfirmOnlineTitle => 'Go online?';
  String get presenceConfirmOnlineMessage =>
      'Boys will see you in Online Hosts and can call you. They will also be told that you are online now.';
  String get presenceConfirmOnlineAction => 'Go online';
  String get presenceConfirmOfflineTitle => 'Go offline?';
  String get presenceConfirmOfflineMessage =>
      'You will be hidden from Online Hosts and boys cannot call you until you go online again.';
  String get presenceConfirmOfflineAction => 'Go offline';

  String get commonSaving => 'Saving…';

  String get commonSignIn => 'Sign in';

  String get discoveryActionInterest => 'Interest';

  String get discoveryDiscoverProfilesUnavailable => 'Profiles unavailable';

  String get discoveryExploreActionAudio => 'Audio';

  String get discoveryExploreActionChat => 'Chat';

  String get discoveryExploreActionVideo => 'Video';

  String get discoveryExploreAge => 'Age';

  String get discoveryExploreAgeAny => 'Any';

  String discoveryExploreAgeChip(Object range) => 'Age $range';

  String get discoveryExploreAvailableFor => 'Available for';

  String get discoveryExploreCity => 'City';

  String get discoveryExploreClearAll => 'Clear All';

  String get discoveryExploreEmptyMessage =>
      'Try another search or clear a filter.';

  String get discoveryExploreEmptyTitle => 'No profiles found';

  String get discoveryExploreEyebrow => 'EXPLORE PROFILES';

  String get discoveryExploreFilterAll => 'All';

  String get discoveryExploreFoundSuffix => 'found';

  String get discoveryExploreInterest => 'Interest';

  String get discoveryExploreMoreFilters => 'More filters';

  String discoveryExploreMoreFiltersLabel(bool active) =>
      active ? 'More filters, active' : 'More filters';

  String get discoveryExploreOnlineEmptyMessage =>
      'Members appear here as soon as they come online. Check back soon, or explore every profile.';

  String get discoveryExploreOnlineEmptyTitle => 'Nobody is online right now';

  String get discoveryExploreOnlineNow => 'Online now';

  String get discoveryExploreOnlineTooltip =>
      'Show only members who are online now';

  String discoveryExploreOpenProfile(Object name) {
    return 'Open $name';
  }

  String discoveryExplorePeopleCount(int count) =>
      count == 1 ? '1 person' : '$count people';

  String discoveryExplorePeopleFound(int count) =>
      '${discoveryExplorePeopleCount(count)} $discoveryExploreFoundSuffix';

  String discoveryExploreRemoveFilter(Object name) => 'Remove $name';

  String get discoveryExploreReset => 'Reset';

  String get discoveryExploreSearchHint => 'Search by name, city or interest';

  String get discoveryExploreShowResults => 'Show results';

  String get discoveryExploreSortRecent => 'Most Recent';

  String get discoveryExploreSortRecommended => 'Recommended';

  String discoveryExploreSortLabel(Object sort) => 'Sort by $sort';

  String get discoveryExploreSubtitle =>
      'Search profiles and discover shared interests.';

  // W4 online
  String get discoveryOnlineEyebrow => 'NOW ONLINE · LIVE';

  String get discoveryOnlineSubtitle =>
      'Members who are online right now. Say hello or start a call while they’re here.';

  String get discoveryOnlineSearchHint => 'Search online members';

  String get discoveryOnlineAgeLabel => 'Age';

  String get discoveryOnlineAgeAny => 'Any age';

  String get discoveryOnlineActionVideo => 'Video';

  String get discoveryOnlineActionAudio => 'Audio';

  String get discoveryOnlineActionChat => 'Chat';

  String get discoveryOnlineBadge => 'Online';

  String get discoveryOnlineInterested => 'Interested';

  String get discoveryOnlineExploreProfiles => 'Explore profiles';

  String get discoveryOnlineLoadFailed => 'Profiles could not be loaded.';

  String get discoveryOnlineVerified => 'Verified';

  String discoveryOnlineLikeLabel(Object name) => 'Like $name';

  String discoveryOnlineUnlikeLabel(Object name) => 'Remove like for $name';

  String discoveryOnlineVideoCallLabel(Object name) => 'Video call $name';

  String discoveryOnlineAudioCallLabel(Object name) => 'Audio call $name';

  String discoveryOnlineChatLabel(Object name) => 'Chat with $name';

  String get discoveryLikesEmptyMessage =>
      'When someone likes you or shows interest in you, they will appear here. A complete profile with a clear photo helps.';

  String get discoveryLikesEmptyTitle => 'No likes yet';

  String get discoveryLikesEyebrow => 'WHO LIKES YOU';

  String get discoveryLikesReasonInterested => 'Interested in you';

  String get discoveryLikesReasonLiked => 'Liked you';

  String get discoveryLikesReasonLikedInterested => 'Liked you · Interested';

  String get discoveryLikesReasonMutualInterest => 'Mutual interest';

  String get discoveryLikesReasonMutualLike => 'Mutual like';

  String discoveryLikesRowLabel(String title, String reason, String when) {
    return 'View $title. $reason$when';
  }

  String get discoveryLikesRowLiked => 'Liked';

  String discoveryLikesSearchEmptyMessage(String query) {
    return 'Nobody who liked you matches “$query”.';
  }

  String get discoveryLikesSearchEmptyTitle => 'No one found';

  String get discoveryLikesSearchHint => 'Search by name or city…';

  String get discoveryLikesSubtitle =>
      'People who liked you or showed interest in you, newest first. Open a profile to like them back, chat or call.';

  String get discoveryLikesTitle => 'Liked you';

  String get discoveryLikesUnavailable => 'Likes unavailable';

  String get discoveryListClearSearch => 'Clear search';

  String discoveryListShowing(int shown, int total) {
    return 'Showing $shown of $total';
  }

  String get discoveryListTryAgain => 'Try again';

  String get discoveryMatchesEmptyMessage =>
      'When someone you like likes you back, they appear here. Like someone who already liked you to connect straight away.';

  String get discoveryMatchesEmptyTitle => 'No connections yet';

  String get discoveryMatchesEyebrow => 'YOUR CONNECTIONS';

  String get discoveryMatchesLikedEmptyMessage =>
      'Explore profiles and like someone to see them here.';

  String get discoveryMatchesLikedEmptyTitle => 'You haven’t liked anyone yet';

  String get discoveryMatchesLikedSubtitle =>
      'Everyone you liked or showed interest in.';

  String discoveryMatchesSearchEmptyMessage(String query) {
    return 'Nothing matches “$query”. Try another name, city or interest.';
  }

  String get discoveryMatchesSearchEmptyTitle => 'No connections found';

  String get discoveryMatchesSearchHint => 'Search your connections…';

  String get discoveryMatchesSeeLikedYou => 'See who liked you';

  String get discoveryMatchesSubtitle =>
      'People who like you back. The interest is mutual, so say hello.';

  String get discoveryMatchesTabLiked => 'You liked';

  String get discoveryMatchesTagMatch => 'Mutual';

  String get discoveryMatchesUnavailable => 'Profiles could not be loaded';

  String discoveryMatchesWithdraw(String name) {
    return 'Withdraw interest in $name';
  }

  String get discoveryMemberFallbackName => 'LUVZY member';

  String get discoveryProfileAudioCall => 'Audio call';

  String get discoveryProfileBack => 'Back';

  String get discoveryProfileBlockSubtitle =>
      'You will no longer see each other';

  String discoveryProfileBlockTitle(Object name) {
    return 'Block $name';
  }

  String get discoveryProfileIncompleteEdit => 'Edit profile';

  String get discoveryProfileIncompleteMessage =>
      'Add your date of birth and city to discover people, chat and see stories.';

  String get discoveryProfileIncompleteTitle => 'Complete your profile';

  String get discoveryProfileLike => 'Like';

  String get discoveryProfileLiked => 'Liked';

  String get discoveryProfileMember => 'LUVZY MEMBER';

  String get discoveryProfileMessage => 'Message';

  String get discoveryProfileNoBio =>
      'This member has not added an introduction yet.';

  String get discoveryProfileReportOrBlock => 'Report or block this profile';

  String get discoveryProfileReportSubtitle =>
      'Tell the LUVZY team about a problem';

  String get discoveryProfileReportTitle => 'Report this profile';

  String get discoveryProfileSendInterest => 'Send interest';

  String get discoveryProfileUnavailable => 'Profile unavailable';

  String get discoveryProfileUndoInterest => 'Undo interest';

  String get discoveryProfileVerified => 'VERIFIED PROFILE';

  String get discoveryProfileVideoIntro => 'Video call';

  String discoveryToastInterestSent(Object name) {
    return 'Interest sent to $name.';
  }

  String get discoveryToastInterestWithdrawn => 'Interest withdrawn.';

  String discoveryToastLiked(Object name) {
    return 'You liked $name.';
  }

  String get discoveryToastUnliked => 'Like removed.';

  String earningsActivityCallDetails(Object span, Object earned) {
    return '$span · Earned $earned';
  }

  String earningsActivityCallMinutes(Object minutes) => '$minutes min';

  String earningsActivityShortCallReduction(Object amount) {
    return 'Reduced −$amount';
  }

  String get earningsActivityEmptyMessage =>
      'Earnings from calls and chats will appear here.';

  String get earningsActivityEmptyTitle => 'No earnings yet';

  String get earningsActivityHeading => 'Recent activity';

  String get earningsActivityTypeAdjustment => 'Adjustment';

  String get earningsActivityTypeAudio => 'Audio call';

  String get earningsActivityTypeCall => 'Call';

  String get earningsActivityTypeChat => 'Chat package';

  String get earningsActivityTypeVideo => 'Video call';

  String get earningsBalanceLabel => 'WITHDRAWABLE BALANCE';

  String get earningsBalanceRequestWithdrawal => 'Request withdrawal';
  String get earningsBalanceStillNeeded => 'Still needed to withdraw';

  String earningsBalanceTotals(Object lifetime, Object withdrawn) {
    return 'Lifetime $lifetime · Withdrawn $withdrawn';
  }

  String get earningsBalancesInfoMessage =>
      'Calling coins are purchased and cannot be withdrawn. Earnings are credited in rupees from your calls and chats and paid to your verified bank account.';

  String get earningsBalancesInfoTitle => 'Separate balances';

  String get earningsChartEmpty => 'No earnings in this period.';

  String get earningsChartOverviewTitle => 'Earnings overview';

  String get earningsChartPeriodWeek => 'Last 7 days';

  String earningsChartCaption(Object total) {
    return 'Total earnings in this period: $total';
  }

  String get earningsHostsOnlyMessage =>
      'Earnings and withdrawals are available to paid host accounts. Coin purchases and call charges are listed in your wallet.';

  String get earningsHostsOnlyTitle => 'Earnings are for hosts';

  String get earningsPayoutAdd => 'Add payout account';

  String get earningsPayoutEmptyMessage =>
      'Add your bank details to withdraw your earnings.';

  String get earningsPayoutEmptyTitle => 'No payout account yet';

  String get earningsPayoutHeading => 'Payout account';

  String get earningsPayoutPending => 'Pending verification';

  String get earningsPayoutRejected => 'Rejected';

  String get earningsPayoutSaved =>
      'Payout account saved. It will be verified before payouts.';

  String get earningsPayoutSheetBank => 'Bank name';

  String get earningsPayoutSheetEyebrow => 'PAYOUT ACCOUNT';

  String get earningsPayoutSheetHolder => 'Account holder name';

  String get earningsPayoutSheetIfsc => 'IFSC code';

  String get earningsPayoutSheetNote =>
      'Only the last 4 digits are shown after saving. Changing details requires verification again before payouts.';

  String get earningsPayoutSheetNumber => 'Account number';

  String get earningsPayoutShowNumber => 'Show account number';

  String get earningsPayoutHideNumber => 'Hide account number';

  String get earningsPayoutSheetSaving => 'Saving…';

  String get earningsPayoutSheetSubmit => 'Save payout account';

  String get earningsPayoutSheetTitle => 'Bank details';

  String get earningsPayoutUpdate => 'Update payout details';

  String get earningsPayoutVerified => 'Verified';

  String get earningsScreenEyebrow => 'YOUR EARNINGS';

  String get earningsScreenSubtitle => 'Your earnings from calls and chats.';

  String get earningsSummaryHeading => 'Earnings summary';

  String get earningsSummaryThisMonth => 'This month';

  String get earningsSummaryThisWeek => 'This week';

  String get earningsSummaryToday => 'Today';

  String get earningsUnavailableTitle => 'Earnings unavailable';

  String earningsUnderReview(String amount) =>
      '$amount of your earnings is under review and cannot be withdrawn yet.';

  String get earningsWithdrawSheetAmountInvalid =>
      'Enter an amount in rupees, for example 500 or 500.50.';

  String earningsWithdrawSheetAmountLabel(Object minimum) {
    return 'Amount in ₹ · minimum $minimum';
  }

  String earningsWithdrawSheetBelowMinimum(Object minimum) {
    return 'The minimum withdrawal is $minimum.';
  }

  String earningsWithdrawSheetAboveAvailable(Object available) {
    return 'You can withdraw up to your available balance of $available.';
  }

  String earningsWithdrawSheetAvailable(Object available, Object minimum) {
    return 'Available: $available. Minimum $minimum.';
  }

  String get earningsWithdrawSheetEyebrow => 'WITHDRAWAL';

  String earningsWithdrawFeeLabel(Object percent) {
    return 'Service fee ($percent%)';
  }

  String get earningsWithdrawFeeHandling => 'Handling charge';

  String get earningsWithdrawFeeFree => 'FREE';

  String get earningsWithdrawFeeReceive => 'You receive';

  String get earningsWithdrawFeeNote =>
      'The final amount is confirmed by LUVZY when the request is created.';

  String earningsWithdrawalsFeeLine(Object fee, Object net) {
    return 'Fee $fee · You receive $net';
  }

  String earningsWithdrawSheetPaidTo(Object account) {
    return 'Paid to $account';
  }

  String get earningsWithdrawSheetSubmit => 'Submit withdrawal request';

  String get earningsWithdrawSheetSubmitting => 'Submitting…';

  String get earningsWithdrawSheetTitle => 'Request a withdrawal';

  String get earningsWithdrawalsEmptyMessage =>
      'Withdrawals you request will appear here.';

  String get earningsWithdrawalsEmptyTitle => 'No withdrawal requests yet';

  String get earningsWithdrawalsHeading => 'Withdrawal requests';

  String get earningsWithdrawalsRequested =>
      'Withdrawal requested. We will review it soon.';

  String get earningsWithdrawalsStatusApproved => 'Approved';

  String get earningsWithdrawalsStatusCancelled => 'Cancelled';

  String get earningsWithdrawalsStatusCompleted => 'Completed';

  String get earningsWithdrawalsStatusFailed => 'Failed';

  String get earningsWithdrawalsFailedNote =>
      'Payout failed — funds returned to your balance';

  String earningsWithdrawalsPaidReference(Object reference) {
    return 'Reference $reference';
  }

  String earningsPendingLine(Object amount) {
    return '$amount pending';
  }

  String earningsPendingAvailableFrom(Object amount, Object date) {
    return '$amount pending · available from $date';
  }

  String earningsMinimumLabel(Object amount) {
    return 'Minimum withdrawal: $amount';
  }

  String earningsMinimumMore(Object amount) {
    return '$amount more to reach the minimum';
  }

  String get earningsMinimumReached =>
      "You've reached the minimum. You can request a withdrawal.";

  String get earningsMinimumReachedOnly => "You've reached the minimum.";

  String earningsWithdrawalsPendingNoteBy(Object date) {
    return 'Waiting for review · usually paid by $date. You can cancel it until it is reviewed.';
  }

  String earningsWithdrawalsApprovedNoteBy(Object date) {
    return 'Approved — the bank transfer has not been made yet · usually paid by $date.';
  }

  String earningsBalanceReserved(Object amount) {
    return 'Reserved for withdrawal requests: $amount';
  }

  String get earningsBalanceReservedNote =>
      'Reserved money is held for your open withdrawal requests and cannot be withdrawn again. Cancel a pending request to get it back.';

  String earningsWithdrawalsRequestedOn(Object date) {
    return 'Requested $date';
  }

  String get earningsWithdrawalsPendingNote =>
      'Waiting for review. You can cancel it until it is reviewed.';

  String get earningsWithdrawalsApprovedNote =>
      'Approved — the bank transfer has not been made yet.';

  String earningsWithdrawalsPaidOn(Object date, Object reference) {
    return 'Paid on $date · Reference $reference';
  }

  String earningsWithdrawalsPaidOnDate(Object date) {
    return 'Paid on $date';
  }

  String get earningsWithdrawalsReturnedNote =>
      'The amount is back in your available balance.';

  String earningsWithdrawalsCancelledOn(Object date) {
    return 'Cancelled on $date · the amount is back in your available balance.';
  }

  String get earningsWithdrawalsCancelledNote =>
      'Cancelled · the amount is back in your available balance.';

  String get earningsWithdrawalsCancelAction => 'Cancel request';

  String get earningsWithdrawalsCancelConfirmTitle =>
      'Cancel this withdrawal request?';

  String earningsWithdrawalsCancelConfirmMessage(Object amount) {
    return 'The $amount held for this request goes back to your available balance.';
  }

  String get earningsWithdrawalsCancelled =>
      'Withdrawal request cancelled. The amount is back in your available balance.';

  String get earningsWithdrawalsCancelFailed =>
      'The request could not be cancelled. Please try again.';

  String get earningsWithdrawalsStatusPending => 'Pending';

  String get earningsWithdrawalsStatusProcessing => 'Processing';

  String get earningsWithdrawalsStatusRejected => 'Rejected';

  String get errorsBadResponse =>
      'The LUVZY service returned an unreadable response.';

  String get errorsConflict => 'That is not available right now.';

  String get errorsForbidden => 'You are not allowed to do that.';

  String get errorsGenericTryAgain => 'Something went wrong. Please try again.';

  String get errorsInsecureConnection =>
      'A secure (HTTPS) connection to LUVZY is required.';

  String get errorsNetwork =>
      'Could not reach LUVZY. Check your connection and try again.';

  String get networkUnavailableTitleLead => 'Network Not';

  String get networkUnavailableTitleAccent => 'Available';

  String get networkUnavailableMessage =>
      'Please check your internet connection and try again.';

  String get networkUnavailableTipsTitle => 'Quick Tips:';

  String get networkUnavailableTipData => 'Check your Wi-Fi or mobile data';

  String get networkUnavailableTipSignal => 'Make sure you have a good signal';

  String get errorsNotFound => 'That could not be found.';

  String get errorsRateLimited =>
      'Too many attempts. Please wait a moment and try again.';

  String get errorsServer =>
      'The LUVZY service ran into a problem. Please try again.';

  String get errorsSessionExpired => 'Your session has expired. Sign in again.';

  String get errorsSignInRequired => 'Sign in to continue.';

  String get errorsTimeout =>
      'LUVZY is taking too long to respond. Check your connection and try again.';

  String get errorsTls =>
      'A secure connection to LUVZY could not be established.';

  String get errorsUnavailable => 'This feature is temporarily unavailable.';

  String get errorsUnknown =>
      'The LUVZY service could not complete this request.';

  String get errorsUpdateRequired =>
      'Please update LUVZY to the latest version to continue.';

  String get errorsValidation => 'Some details need to be corrected.';

  String get helpContactMessage =>
      'Didn\'t find your answer? Send our team a message.';

  String get helpContactTitle => 'Still need a hand?';

  String get helpFaqUnavailable => 'Help & FAQ unavailable';

  String get helpLinkPrivacy => 'Read the Privacy Policy';

  String get helpLinkTerms => 'View the Terms of Service';

  String get helpNoResultsMessage =>
      'Try other words or another topic, or contact us below.';

  String get helpNoResultsTitle => 'No matching questions';

  String get helpScreenEyebrow => 'Need a hand?';

  String get helpScreenSafetyMessage =>
      'Report or block a member from their profile, manage blocked profiles in the Safety center, and delete your account from My profile.';

  String get helpScreenSafetyTitle => 'Safety and your account';

  String get helpScreenSubtitle => 'Answers to common questions.';

  String get helpSearchLabel => 'Search questions';

  String get helpTopicAll => 'All topics';

  // W3 home
  String get homeHeroEyebrow => 'A PRIVATE SPACE TO CONNECT';

  String get homeHeroText => 'Chat and call with members.';

  String get homeHeroStartRandomCall => 'Start Random Call';

  String get homeHeroExplore => 'Explore People';

  // Home promos: the boy's coin packs and the paid girl's plan rates.
  String get homePromoPacksTitle => 'Coin packs';

  String get homePromoPacksViewAll => 'View all packs';

  String get homePromoPacksLoading => 'Loading coin packs';

  String homePromoPackLine(Object coins, Object price) =>
      '$coins coins · $price';

  String homePromoRatesTitle(Object plan) => 'Your plan rates · $plan';

  String get homePromoRateVideo => 'Video call';

  String get homePromoRateAudio => 'Audio call';

  String homePromoRateChat(Object amount, Object messages) =>
      'You earn $amount per $messages-message chat';

  String get homePromoRatesNote =>
      'Per-unit rates of your current plan. Not a forecast of earnings.';

  String get homePromoRatesAction => 'View host plans';

  String get homePromoRatesLoading => 'Loading your plan rates';

  String get homePromoRatesFailed => 'Your plan rates could not be loaded.';

  String get homeActiveGirlsTitle => 'Online Hosts';

  String get homeActiveBoysTitle => 'Active Boys';

  String get homeActiveText => 'Explore members who are online now.';

  String homeActiveCount(Object count) => '$count active now';

  String get homeViewAllOnline => 'View all online';

  String get homeActiveLoadFailed => 'Active profiles could not be loaded.';

  String get homeTryAgain => 'Try again';

  String get homeActiveEmptyKicker => 'A QUIET MOMENT';

  String get homeActiveEmptyHeading => 'No eligible profiles are online';

  String get homeActiveEmptyText => 'Members appear here when they’re online.';

  String get homeCheckAgain => 'Check again';

  String get homeActiveLoading => 'Loading active profiles';

  String get homeRandomEyebrow => '✦ TRY A RANDOM VIDEO CALL';

  String get homeRandomTitle => 'Random Video Calls';

  String get homeRandomText =>
      'Get a surprise suggestion from active profiles and start a video call with an available host.';

  String get homeRandomNote => 'Verified profiles matched to your balance';

  String get homeRandomFind => 'Find Random Call';

  String get homeStoriesEyebrow => 'YOUR DAILY MOMENT';

  String get homeSpotlightLabel => 'Featured Spotlight';

  String get homeSpotlightToday => 'Today';

  String get homeSpotlightBadge => 'TODAY';

  String get homeSpotlightOnlineNow => 'Online now';

  String get homeSpotlightFeaturedMember => 'Featured member';

  String get homeSpotlightVideoCall => 'Video Call';

  String get homeSpotlightChatNow => 'Chat now';

  String get homeSpotlightGetFeaturedForDay => 'Get featured for a day';

  String get homeSpotlightLoading => 'Loading featured spotlight';

  String get homeSpotlightStatusEyebrow => 'YOUR FEATURED SPOTLIGHT';

  String get homeSpotlightActiveTitle => "You're in the Spotlight!";

  String get homeSpotlightScheduledTitle => 'Your Spotlight Is Scheduled';

  String homeSpotlightActiveText(Object reference) =>
      'Your profile is featured today. Booking $reference.';

  String homeSpotlightScheduledText(Object dates) =>
      'Your profile will be featured on $dates.';

  String get homeSpotlightManage => 'Manage Spotlight';

  String get homeSpotlightViewBooking => 'View Booking';

  String get homeSpotlightFeaturedToday => "You're featured today";

  String get homeSpotlightScheduledLabel => "You're scheduled";

  String get homeSpotlightPromoEyebrow => 'FEATURED SPOTLIGHT';

  String get homeSpotlightPromoTitle => 'Your Moment in the Spotlight';

  String get homeSpotlightPromoText =>
      'Feature your profile and get noticed by more people.';

  String get homeSpotlightGetFeatured => 'Get Featured';

  String get homeSpotlightUnavailable => 'Bookings temporarily unavailable';

  String get homeLikedTitle => 'Liked you';

  String get homeLikedText => 'People who liked you or showed interest in you.';

  String homeLikedCount(int count) => count == 1 ? '1 person' : '$count people';

  String get homeLikedViewAll => 'View all likes';

  String get homeLikedEmpty =>
      'When someone likes you or shows interest in you, they’ll appear here.';

  String get homeLikedError => 'Likes could not be loaded.';

  String get homeLikedLoading => 'Loading likes';

  String get homeLikedRecently => 'Recently';

  String get homeLoadFailed => 'Home could not be loaded.';

  // Used by the shell header's balance chip.
  String get homeBalanceTitle => 'Your coin balance';

  String homeLikedCardLabel(Object name, Object reason) =>
      "View $name's profile. $reason";

  String get legalEyebrow => 'Legal';

  String get legalGuidelinesSubtitle => 'How we keep LUVZY respectful.';

  String get legalGuidelinesTitle => 'Community Guidelines';
  String get legalChildSafetyTitle => 'Child Safety Standards';
  String get legalChildSafetySubtitle =>
      'How we protect children and handle reports.';
  String get legalMemberTermsEyebrow => 'Before you continue';
  String get legalMemberTermsTitle => 'Accept our terms';
  String get legalMemberTermsSubtitle =>
      'Read and accept the Terms of Service and Community Guidelines to keep '
      'posting, chatting and calling.';
  String get legalMemberTermsAccept => 'Accept';
  String get legalMemberTermsLater => 'Later';
  String get legalMemberTermsReadTerms => 'Read the Terms of Service';
  String get legalMemberTermsReadGuidelines => 'Read the Community Guidelines';
  String get legalMemberTermsConsent =>
      'I also accept the Terms of Service and Community Guidelines';
  String get legalMemberTermsOutdated =>
      'These documents were just updated. Please read them again.';
  String get legalMemberTermsAccepted => 'Thank you. Terms accepted.';
  String get registrationFormTermsConsent =>
      'I agree to the Terms of Service and Community Guidelines';
  String get registrationFormReadGuidelines => 'Read the Community Guidelines';

  String get legalHostTermsAccept => 'Accept and continue';

  String get legalHostTermsAccepted =>
      'Thank you. Your acceptance has been recorded.';

  String get legalHostTermsAccepting => 'Submitting…';

  String get legalHostTermsConsent =>
      'I have read and accept the Host Terms & Conditions.';

  String get legalHostTermsEarnings => 'View or withdraw your earnings';

  String get legalHostTermsEyebrow => 'Host Terms';

  String get legalHostTermsOutdated =>
      'The Host Terms were just updated. Please review them again.';

  String get legalHostTermsReadFull => 'Read the full Terms of Service';

  String get legalHostTermsSubtitle =>
      'Read the Host Terms & Conditions below and accept them to continue.';

  String get legalHostTermsTitle => 'Our Host Terms have been updated';

  String get legalHostTermsTitleNew => 'Accept the Host Terms';

  String legalHostTermsVersion(String version) {
    return 'Version $version';
  }

  String get legalLoadErrorTitle => 'Couldn\'t load this page';

  String get legalPrivacySubtitle => 'How LUVZY handles personal information.';

  String get legalPrivacyTitle => 'Privacy Policy';

  String get legalStaleMessage => 'We couldn\'t check for the latest version.';

  String get legalStaleTitle => 'Showing the copy last loaded';

  String get legalTermsSubtitle => 'The agreement for using LUVZY.';

  String get legalTermsTitle => 'Terms of Service';

  String legalUpdated(String date) {
    return 'Last updated: $date';
  }

  String get notificationsCategoryAll => 'All';

  String get notificationsCategoryCalls => 'Calls';

  String get notificationsCategoryChats => 'Chats';

  String get notificationsCategoryMatches => 'Connections';

  String get notificationsCategorySystem => 'System';

  String get notificationsInboxEmptyMessage =>
      'New in-app notifications will appear here.';

  String get notificationsInboxEmptyTitle => 'Your inbox is empty';

  String get notificationsInboxUnavailableTitle => 'Inbox unavailable';

  String get notificationsScreenEyebrow => 'IN THE LOOP';

  String get notificationsScreenMarkAllRead => 'Mark all read';

  String get notificationsScreenSubtitle =>
      'Updates sent to your LUVZY in-app inbox.';

  String get notificationsToastAllRead => 'All notifications marked as read.';

  String get notificationsUnreadLabel => 'Unread';

  String get profileDobLabel => 'Date of birth';

  String get profileDobLabelRequired => 'Date of birth *';

  String get profileEditCityInvalid => 'Enter a valid city name.';

  String get profileEditCityLabel => 'City *';

  String get profileEditEyebrow => 'Personal details';

  String get profileEditInterests => 'Interests';

  String get profileEditIntroLabel => 'Short introduction';

  String get profileEditNameHelp => 'Your name cannot be changed here.';

  String get profileEditNameLabel => 'Name';

  String get profileEditOccupationLabel => 'Occupation';

  String get profileEditPhotoAdd => 'Add a clear photo of yourself.';

  String get profileEditPhotoApproved => 'Approved.';

  String get profileEditPhotoChange => 'Change';

  String get profileEditPhotoPending =>
      'Under review. It will appear once approved.';

  String get profileEditPhotoRejected =>
      'Not approved. Please choose another photo.';

  String profileEditPhotoRejectedReason(Object reason) {
    return 'Not approved: $reason';
  }

  String get profileEditPhotoTitle => 'Profile photo';

  String get profileEditSave => 'Save changes';

  String get profileEditSubtitle => 'Tell people a little about yourself.';

  String get profileEditTitle => 'Edit profile';

  String get profileEditUpdated => 'Profile updated.';

  String get profileEditUploading => 'Uploading…';

  String get profileMyProfileAboutEyebrow => 'A little about you';

  String get profileMyProfileAccountMessage =>
      'Your profile is stored on your LUVZY account. New profile photos are reviewed before other members can see them.';

  String get profileMyProfileAccountTitle => 'Your account';

  String get profileMyProfileAccountTypeBoy => 'Boy account';

  String get profileMyProfileAccountTypeGirl => 'Girl account';

  String profileMyProfileAge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years',
      one: '$count year',
    );
    return '$_temp0';
  }

  String get profileMyProfileBioEmpty => 'Tell people what makes you, you.';

  String get profileMyProfileEditTooltip => 'Edit profile';

  String get profileMyProfileEyebrow => 'Your own space';

  String get profileMyProfileHelpSubtitle => 'Answers to common questions';

  String get profileMyProfileLikedYouTitle => 'Liked you';

  String get profileMyProfileLikesSubtitle =>
      'People who liked you or showed interest';

  String get profileMyProfileMatchesSubtitle =>
      'Mutual connections and people you liked';

  String get profileMyProfilePhotoPending => 'Photo under review';

  String get profileMyProfilePresenceHelp =>
      'Members can call you only while you are online.';

  String get profileMyProfileSafetySubtitle =>
      'Privacy, reporting and blocking';

  String get profileMyProfileSettingsSubtitle => 'Preferences and availability';

  String get profileMyProfileSignOutMessage =>
      'Sign in again with your mobile number and a verification code.';

  String get profileMyProfileSignOutTitle => 'Sign out of LUVZY?';

  String get profileMyProfileSubtitle => 'How other members see you.';

  String get profileMyProfileUnavailable => 'Profile unavailable';

  String get profilePhotoSubmitted =>
      'Photo submitted. It will appear once it has been reviewed.';

  String profilePhotoTooLarge(Object size) => 'Choose a photo under $size.';

  String profilePhotoUnsupportedType(Object formats) =>
      'Choose a $formats photo.';

  String get profilePhotoUpdated => 'Profile photo updated.';

  String get registrationFormAdultConsent =>
      'I confirm I am 18 or older and accept the Terms and Privacy Policy.';

  String get registrationFormBoy => 'Boy';

  String get registrationFormCity => 'City';

  String get registrationFormCityRequired => 'Please enter your city.';

  String get registrationFormCreating => 'Creating account…';

  String get registrationFormFullName => 'Full name';

  String get registrationFormGirl => 'Girl';

  String get registrationFormNotificationsApp => 'Enable in-app notifications.';

  String registrationFormPhoneVerified(Object phone) {
    return 'Mobile number verified: +91 $phone';
  }

  String get registrationFormProfileType => 'Profile type';

  String get registrationFormReadPrivacy => 'Read the Privacy Policy';

  String get registrationFormReadTerms => 'Read the Terms';

  String get registrationFormSecureMessage =>
      'Your verified mobile number is protected by a short-lived, one-time registration token.';

  String get registrationFormSecureTitle => 'Secure account creation';

  String get registrationFormSubmit => 'Create account';

  String get registrationFormSubtitle =>
      'Your mobile number is verified. Finish your profile to continue.';

  String get safetyBlockConfirm => 'Block';

  String safetyBlockDone(Object name) {
    return '$name was blocked.';
  }

  String safetyBlockDoneChat(Object name) {
    return 'Messages from $name are blocked.';
  }

  String get safetyBlockMessage =>
      'They will not be able to find you or message you. You can unblock them later in the Safety center.';

  String get safetyBlockScopeAll => 'Block on LUVZY';

  String get safetyBlockScopeChat => 'Block messages only';

  String safetyBlockTitle(Object name) {
    return 'Block $name?';
  }

  String get safetyBlockedEmptyMessage =>
      'Profiles you block are hidden from your discovery.';

  String get safetyBlockedEmptyTitle => 'No blocked profiles';

  String get safetyBlockedFooter =>
      'Unblocking lets the member find or message you again.';

  String safetyBlockedRow(Object title) {
    return '$title · blocked';
  }

  String get safetyBlockedScopeAll => 'Blocked on LUVZY';

  String get safetyBlockedScopeChat => 'Messages only';

  String get safetyBlockedSubtitle =>
      'Members you blocked on LUVZY or for messages.';

  String get safetyBlockedTitle => 'Blocked profiles';

  String get safetyBlockedUnavailable => 'Blocked profiles unavailable';

  String get safetyBlockedUnblock => 'Unblock';

  String safetyBlockedUnblocked(Object name) {
    return '$name unblocked.';
  }

  String get safetyBlockedUnblocking => 'Unblocking…';

  String get safetyCenterConsentBody =>
      'Your microphone and camera start only after you place or accept a call, and you can end any call at any time.';

  String get safetyCenterConsentTitle => 'Consent before calling';

  String get safetyCenterDeleteSubtitle => 'Close your LUVZY account.';

  String get safetyCenterEyebrow => 'Your safety';

  String get safetyCenterHelpSubtitle =>
      'Answers about safety, blocking and reporting.';

  String get safetyCenterPaceBody =>
      'Keep conversations respectful and share only what feels comfortable.';

  String get safetyCenterPaceTitle => 'Take your time';

  String get safetyCenterReportBody =>
      'Open a member\'s profile and choose Report or block at any time. Blocked members are hidden from you and cannot see you.';

  String get safetyCenterReportTitle => 'Report or block anyone';

  String get safetyCenterReportsMessage =>
      'Reports are sent to the LUVZY team for review. You can report the same member again once an earlier report has been resolved.';

  String get safetyCenterReportsTitle => 'Reports are reviewed';

  String get safetyCenterSubtitle =>
      'Private, respectful connections start with control.';

  String get safetyDeleteAccountAction => 'Delete account';

  String get safetyDeleteAccountBody =>
      'Deleting your account is immediate and permanent. You will be signed out and it cannot be undone.';

  String get safetyDeleteAccountClosed => 'Your account has been closed.';

  String get safetyDeleteAccountConfirmHelp =>
      'Capital letters, exactly as shown.';

  String safetyDeleteAccountConfirmLabel(Object word) {
    return 'Type $word to confirm';
  }

  String get safetyDeleteAccountDeleting => 'Deleting…';

  String get safetyDeleteAccountNote =>
      'Erased: your profile, photos, stories, comments, likes, chat message text and registered devices.\n\n'
      'Kept: financial and accounting records with personal details minimised, consent records, and, for members suspended for violations, safety records for a limited period (see our Privacy Policy).\n\n'
      'Unspent coins and unpaid earnings are forfeited.\n\n'
      'End any active call first. A pending withdrawal must be completed before you can delete your account.';

  String get safetyDeleteAccountReasonHint => 'Why are you leaving?';

  String get safetyDeleteAccountReasonLabel => 'Reason (optional)';

  String get safetyDeleteAccountTitle => 'Delete your account?';

  String safetyReportAlsoBlock(Object name) {
    return 'Also block $name';
  }

  String get safetyReportCategoryHarassment => 'Harassment';

  String get safetyReportCategoryImpersonation => 'Impersonation';

  String get safetyReportCategoryInappropriateContent =>
      'Inappropriate content';

  String get safetyReportCategoryOther => 'Something else';
  String get safetyReportCategoryMinorInvolved => 'Minor involved';
  String get safetyReportCategoryChildExploitation =>
      'Suspected child exploitation';
  String get safetyReportCategoryCsam => 'Child sexual abuse material';
  String get safetyReportCategoryGrooming => 'Grooming or solicitation';
  String get safetyReportCategorySeriousSafety =>
      'Other serious safety concern';
  String get safetyReportCategoryOfflineMeeting =>
      'Offline meeting or payment request';
  String get safetyReportChildSafetyGroup => 'Child safety';
  String get safetyReportEmergencyHelper =>
      'If someone is in immediate danger, contact local emergency services.';

  String get safetyReportCategorySpam => 'Spam';

  String get safetyReportDetailsHint => 'Tell us what happened';

  String get safetyReportDetailsLabel => 'Details (optional)';

  String get safetyReportDuplicate =>
      'You already reported this profile. Our team is reviewing it.';

  String safetyReportDuplicateBlocked(Object name) {
    return 'You already reported this profile. Our team is reviewing it. $name was blocked.';
  }

  String get safetyReportSend => 'Send report';

  String get safetyReportSent =>
      'Report sent. Thank you for helping keep LUVZY safe.';

  String safetyReportSentBlocked(Object name) {
    return 'Report sent. Thank you for helping keep LUVZY safe. $name was blocked.';
  }

  String get safetyReportSubtitle => 'What is the problem?';

  String get safetyReportTitle => 'Report this profile';
  String get safetyMenuTooltip => 'Safety';
  String get safetyMenuReport => 'Report';
  String get safetyMenuBlock => 'Block';

  String get settingsLinkContactSubtitle => 'Send a message to the LUVZY team.';

  String get settingsLinkHelpSubtitle => 'FAQs, guides and support.';

  String get settingsLinkHelpTitle => 'Help center';

  String get settingsCommunicationTitle => 'Calls and chat';

  String get settingsCommunicationSubtitle => 'Choose how boys can reach you.';

  String get settingsCommunicationKeepOne =>
      'Keep at least one way to reach you turned on.';
  String settingsToggleConfirmTitle(String setting, {required bool on}) =>
      on ? 'Turn on $setting?' : 'Turn off $setting?';
  String get settingsToggleConfirmMessage =>
      'You can change this again at any time in Settings.';
  String get settingsToggleConfirmOn => 'Turn on';
  String get settingsToggleConfirmOff => 'Turn off';

  String get settingsCommunicationVideoTitle => 'Video calls';

  String get settingsCommunicationVideoOn => 'Boys can video call you.';

  String get settingsCommunicationVideoOff =>
      'Off: boys cannot video call you.';

  String get settingsCommunicationAudioTitle => 'Audio calls';

  String get settingsCommunicationAudioOn => 'Boys can audio call you.';

  String get settingsCommunicationAudioOff =>
      'Off: boys cannot audio call you.';

  String get settingsCommunicationChatTitle => 'Chat';

  String get settingsCommunicationChatOn => 'Boys can message you.';

  String get settingsCommunicationChatOff =>
      'Off: boys cannot message you. Past chats stay readable.';

  String get settingsScreenPromotionalTitle => 'Promotional notifications';

  String get settingsScreenPromotionalDescription =>
      'Offers and campaigns. Essential account, payment and call notifications are not affected.';

  String get settingsScreenNotificationsDescription =>
      'Choose whether you receive in-app inbox messages.';

  String get settingsScreenOnlineDescription => 'Show your profile as active.';

  String get settingsScreenOfflineAlertsTitle => 'Offline alerts';

  String get settingsScreenOfflineAlertsDescription =>
      "Get a phone notification when you're switched offline.";

  String get settingsToastStale =>
      'Your settings changed elsewhere. We loaded the latest ones.';

  String settingsToastTurnedOn(Object setting) {
    return '$setting turned on.';
  }

  String settingsToastTurnedOff(Object setting) {
    return '$setting turned off.';
  }

  String get storiesCommentsToastPosted => 'Comment posted.';

  String get storiesCommentsToastReplyPosted => 'Reply posted.';

  String get storiesCommentsToastDeleted => 'Comment deleted.';

  String get supportThreadToastSent => 'Message sent to support.';

  String get callsToastRemoved => 'Call removed from your history.';

  String get callsClearAction => 'Clear history';

  String get callsClearConfirmTitle => 'Clear call history?';

  String get callsClearConfirmMessage =>
      'Finished calls will be removed from your call history on all your devices. A call still in progress, and any call after it, stays. This cannot be undone.';

  String get callsClearConfirm => 'Clear';

  String get callsToastCleared => 'Call history cleared.';

  String get settingsScreenOnlineTitle => 'Online availability';

  String get settingsScreenSubtitle => 'Control your profile and privacy.';

  String get settingsScreenUnavailable => 'Settings unavailable';

  String get storiesAddCaptionHint => 'Add a caption (optional)';

  String get storiesAddLive => 'Your story is live.';

  String storiesAddPhotoTooLarge(Object size) => 'Choose a photo under $size.';

  String get storiesAddShare => 'Share story';

  String get storiesAddSubmitted =>
      'Story submitted for review. It goes live once approved.';

  String get storiesAddUnavailable => 'Stories are not available right now.';

  String storiesAddVideoTooLarge(Object size) => 'Choose a video under $size.';

  // W5 stories
  String get storiesAddDropTitle => 'Add a photo or video';

  String get storiesAddChooseGallery => 'Choose from gallery';

  String storiesAddTypesHint(Object photos, Object videos) =>
      'Photos: $photos. Videos: $videos.';

  String storiesAddLimitPhoto(Object size) => 'Photos up to $size';

  String storiesAddLimitVideo(Object size) => 'Videos up to $size';

  String storiesAddLimitSeconds(Object seconds) => 'Up to $seconds seconds';

  String get storiesAddChange => 'Change';

  String storiesAddUploading(Object percent) => 'Uploading $percent%';

  String get storiesAddProcessing => 'Processing…';

  String get storiesAddSharing => 'Sharing…';

  String get storiesAddVideoUnavailable => 'Preview not available';

  String get storiesAddPlayPreview => 'Play preview';

  String get storiesAddPausePreview => 'Pause preview';

  String storiesCommentsAgoDays(Object days) {
    return '${days}d';
  }

  String storiesCommentsAgoHours(Object hours) {
    return '${hours}h';
  }

  String storiesCommentsAgoMinutes(Object minutes) {
    return '${minutes}m';
  }

  String get storiesCommentsAgoNow => 'now';

  String get storiesCommentsCancelReply => 'Cancel reply';

  String get storiesCommentsDelete => 'Delete comment';

  String get storiesCommentsEmpty =>
      'No comments yet. Be the first to say something kind.';

  String get storiesCommentsHint => 'Add a thoughtful comment…';

  String get storiesCommentsReply => 'Reply';

  String get storiesCommentsReplyHint => 'Write a reply…';

  String storiesCommentsReplyingTo(Object name) {
    return 'Replying to $name';
  }

  String get storiesCommentsSend => 'Send';

  String get storiesCommentsTitle => 'Comments';

  String storiesCommentsViewReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'View $count replies',
      one: 'View $count reply',
    );
    return '$_temp0';
  }

  String get storiesDeleteConfirm => 'Delete story';

  String get storiesDeleteDone => 'Your story was deleted.';

  String get storiesTurnedOff => 'Stories are turned off right now.';

  String get storiesDeleteMessage =>
      'It will be removed for everyone. This cannot be undone.';

  String get storiesDeleteTitle => 'Delete this story?';

  String get storiesOwnAddAnother => 'Add another story';

  String get storiesReportDuplicate => 'You already reported this story.';

  String get storiesReportFakeOrMisleading => 'Fake or misleading';

  String get storiesReportHarassment => 'Harassment';

  String get storiesReportInappropriateMedia => 'Inappropriate photo or video';

  String get storiesReportNudity => 'Nudity';

  String get storiesReportOther => 'Something else';

  String get storiesReportSent => 'Story reported for review.';

  String get storiesReportSpam => 'Spam';

  String get storiesReportTitle => 'Report this story';

  String get storiesSectionEmpty => 'No Stories Yet';

  String get storiesSectionProfileIncomplete =>
      'Complete your profile (date of birth and city) to see and share stories.';

  String get storiesSectionReviewNote =>
      'Stories you share may be reviewed before they appear.';

  String get storiesSectionSubtitle =>
      'Real moments, daily updates, and stories from people on Luvzy.';

  String get storiesSectionTitle => 'Stories';

  String get storiesSectionUnavailableTitle => 'Stories unavailable';

  String get storiesTileAdd => 'Add story';

  String get storiesTileYours => 'Your story';

  String storiesViewerAuthorLine(Object ago, Object name) {
    return '$name · $ago';
  }

  String get storiesViewerClose => 'Close';
  String storiesViewerPosition(int index, int count) =>
      'Story $index of $count';

  String get storiesViewerCommentsTooltip => 'Comments';

  String storiesViewerDaysAgo(Object days) {
    return '${days}d ago';
  }

  String storiesViewerHoursAgo(Object hours) {
    return '${hours}h ago';
  }

  String get storiesViewerJustNow => 'Just now';

  String get storiesViewerMediaError => 'This story could not be loaded.';

  String storiesViewerMinutesAgo(Object minutes) {
    return '${minutes}m ago';
  }

  String get storiesViewerOwnLabel => 'YOUR STORY';

  String get storiesViewerMoreTooltip => 'More options';

  String get storiesViewersTooltip => 'Viewers';

  String get storiesViewersTitle => 'Viewers';

  String storiesViewersCount(int count) {
    return count == 1 ? '1 viewer' : '$count viewers';
  }

  String get storiesViewersEmpty => 'No views yet';

  String get storiesReportMenuItem => 'Report';

  String storiesOpenProfile(Object name) {
    return 'Open $name\'s profile';
  }

  String get storiesDeleteMenuItem => 'Delete story';

  String storiesViewerOwnLine(Object status) {
    return 'Your story · $status';
  }

  String get storiesViewerReactOpen => 'React';

  String storiesViewerReactTooltip(Object emoji) {
    return 'React $emoji';
  }

  String get storiesViewerReactionRemoved => 'Reaction removed.';

  String get storiesViewerReactionSent => 'Reaction sent.';

  String storiesViewerStats(Object comments, Object reactions, Object views) {
    return '$views views · $reactions reactions · $comments comments';
  }

  String get storiesViewerStatusExpired => 'Expired';

  String get storiesViewerStatusLive => 'Live';

  String storiesViewerStatusLiveAgo(Object ago) {
    return 'Live · $ago';
  }

  String get storiesViewerStatusPending => 'Awaiting review';

  String get storiesViewerStatusRejected => 'Not approved';

  String storiesViewerStatusRejectedReason(Object reason) {
    return 'Not approved · $reason';
  }

  String get storiesViewerToday => 'Today';

  String get supportBackToRequests => 'Back to requests';

  String get supportContactUsSubtitle =>
      'Get help with your account, coins, earnings, host plan, safety or technical issues.';

  String get supportContactUsTitle => 'Contact us';

  String get supportEyebrow => 'Support & help';

  String supportFilterAll(int count) {
    return 'All ($count)';
  }

  String supportFilterOpen(int count) {
    return 'Open ($count)';
  }

  String supportFilterResolved(int count) {
    return 'Resolved ($count)';
  }

  String get supportMessageHint => 'Tell us what happened';

  String get supportMessageLabel => 'Message';

  String supportMessageMax(int max) {
    return 'Keep the message to $max characters or fewer.';
  }

  String supportMessageMin(int min) {
    return 'Use at least $min characters for the message.';
  }

  String get supportMessageRequired => 'Enter your message.';

  String get supportNewRequest => 'New request';

  String get supportNewRequestSubtitle =>
      'Pick a topic and tell us what happened.';

  String get supportReplyEmpty => 'Type a message first.';

  String get supportReplyHint => 'Write a reply';

  String get supportReplySend => 'Send reply';

  String get supportRequestSent =>
      'Thanks! Your request was sent. Our team will reply here.';

  String get supportRequestsEmptyMessage =>
      'Write to us and our team will reply here.';

  String get supportRequestsEmptyTitle => 'No requests yet';

  String get supportRequestsNoneInFilter => 'Nothing here';

  String get supportRequestsNoneInFilterMessage =>
      'No requests match this filter.';

  String get supportRequestsUnavailable => 'Requests unavailable';

  String get supportResponseTime => 'We usually reply within 24 hours.';

  String get supportSendRequest => 'Send request';

  String get supportSenderYou => 'You';

  String get supportSending => 'Sending…';

  String get supportStatusInProgress => 'In progress';

  String get supportStatusOpen => 'Open';

  String get supportStatusResolved => 'Resolved';

  String get supportSubjectHint => 'A short summary';

  String get supportSubjectLabel => 'Subject';

  String supportSubjectMax(int max) {
    return 'Keep the subject to $max characters or fewer.';
  }

  String supportSubjectMin(int min) {
    return 'Use at least $min characters for the subject.';
  }

  String get supportSubjectRequired => 'Enter a subject.';

  String get supportThreadNotFound => 'This request was not found.';

  String get supportThreadNotFoundMessage =>
      'Open it from your list of requests.';

  String get supportThreadResolvedNote =>
      'This request is resolved. Writing again reopens it.';

  String get supportThreadTitle => 'Your request';

  String get supportThreadUnavailable => 'Request unavailable';

  String get supportTopicAccount => 'Account';

  String get supportTopicCoins => 'Coins';

  String get supportTopicEarnings => 'Earnings';

  String get supportTopicHostPlan => 'Host plan';

  String get supportTopicLabel => 'Topic';

  String get supportTopicSafety => 'Safety';

  String get supportTopicTechnical => 'Technical issue';

  String supportUnreadReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread replies',
      one: '1 unread reply',
    );
    return '$_temp0';
  }

  String get validationDobMinAge =>
      'You must be at least 18 years old to join.';

  String get validationDobRequired => 'Please select your date of birth.';

  String get validationDobYear =>
      'Please check the year in your date of birth.';

  String get validationMobileLength =>
      'Enter exactly 10 digits for your mobile number.';

  String get validationMobilePrefix =>
      'Mobile number should start with 6, 7, 8 or 9.';

  String get validationMobileRequired => 'Please enter your mobile number.';

  String get validationNameCharacters =>
      'Use letters and spaces only (hyphens and apostrophes are allowed).';

  String get validationNameMin => 'Name must contain at least 2 characters.';

  String get validationNameRequired => 'Please enter your full name.';

  String get walletBalanceLabel => 'AVAILABLE CALLING BALANCE';

  String get walletCheckoutPlayMessage =>
      'Payments are processed by Google Play. LUVZY never sees your card or UPI details.';

  String get walletCheckoutPlayTitle => 'Google Play checkout';

  String get walletCheckoutSecureMessage =>
      'Payments are processed securely by Razorpay. Your card or UPI details never reach LUVZY.';

  String get walletCheckoutSecureTitle => 'Secure checkout';

  String get walletCheckoutTestMessage =>
      'Payments use Razorpay test mode. No real money is charged.';

  String get walletCheckoutTestTitle => 'Razorpay test mode';

  String get walletCoinsInfoMessage =>
      'Coins are added once your payment is confirmed. Every purchase and call charge is listed in your transaction history.';

  String get walletCoinsInfoTitle => 'Your coins';

  String get walletConfirmPackConfirm => 'Continue to payment';

  String walletConfirmPackMessage(Object coins, Object price) {
    return 'Buy $coins coins for $price? You will pay securely with Razorpay.';
  }

  String walletConfirmPackMessagePlay(Object coins, Object price) {
    return 'Buy $coins coins for $price? You will pay with Google Play.';
  }

  String walletConfirmPackMessageTest(Object coins, Object price) {
    return 'Buy $coins coins for $price? You will pay securely with Razorpay. Razorpay test mode is on, so no real money is charged.';
  }

  String get walletConfirmPackTitle => 'Confirm coin pack';

  String get walletConfirmingMessage =>
      'Please keep this screen open while Razorpay and LUVZY confirm the payment.';

  String get walletConfirmingMessagePlay =>
      'Please keep this screen open while Google Play and LUVZY confirm the payment.';

  String get walletConfirmingTitle => 'Confirming your payment';

  String walletHistoryBalanceAfter(Object balance) {
    return 'Balance $balance coins';
  }

  String get walletHistoryEmptyMessage =>
      'Coin purchases and call charges will appear here.';

  String get walletHistoryEmptyTitle => 'No transactions yet';

  String get walletHistoryHeading => 'Transaction history';

  String get walletHistoryUnavailableTitle => 'History unavailable';

  String get walletPackBuyHint => 'Buy';

  String walletPackBonusFlat(Object bonus) {
    return '+$bonus bonus';
  }

  String walletPackBonusPercent(Object percent) {
    return '$percent% More';
  }

  String walletPackTotalCoins(Object coins) {
    return '$coins coins';
  }

  String get walletPacksEmptyMessage =>
      'Coin packs will appear here when they are available.';

  String get walletPacksEmptyTitle => 'No coin packs yet';

  String get walletPacksHeading => 'Choose a coin pack';

  String get walletPacksUnavailableTitle => 'Coin packs unavailable';

  String get walletPurchaseCancelled =>
      'Payment cancelled. You have not been charged.';

  String get walletPurchaseCheckoutFailed =>
      'Payment checkout could not be opened.';

  String walletPurchaseCoinsAdded(Object coins) {
    return '$coins coins added to your wallet.';
  }

  String get walletPurchaseFailed =>
      'The payment did not go through. Please try again.';

  String get walletPurchaseNotCompleted => 'The payment was not completed.';

  String get walletPurchaseNotConfirmed =>
      'Your payment could not be confirmed. Please try again.';

  String get walletPurchasePending =>
      'Your payment is still being confirmed. Coins are added automatically once it completes.';

  String get walletPurchasePlayCancelled =>
      'Google cancelled this purchase. You have not been charged.';

  String get walletPlayPricePlaceholder => '—';

  String get walletPlayPriceUnknown => 'Price not available yet';

  String get walletPlayPriceUnavailable =>
      'The Google Play price for this pack is not available right now. Please try again in a moment.';

  String get walletPurchasePlayLiveRefused =>
      'This test version of LUVZY accepts only Google Play test purchases. No coins were added, and Google Play refunds this purchase automatically.';

  String get walletPurchasePlayOrderClosed =>
      'This purchase can no longer be applied because its order is closed. If Google charged you, it is refunded automatically; contact support if it is not.';

  String get walletPurchasePlayRejected =>
      'The Google Play purchase could not be verified. If you were charged, the coins are added once it is confirmed; contact support if they are not.';

  String get walletPurchasePlayTestRefused =>
      'Test purchases are not accepted. Please buy with a real payment.';

  String get walletPurchaseRecovering =>
      'A previous purchase is being restored. Your coins are added once Google confirms it.';

  String get walletPurchaseWalletUnsupported =>
      'That wallet is not supported inside LUVZY. Choose card, UPI or net banking instead.';

  String get walletPurchasesNotInAppMessage =>
      'Coin purchases are not available in the app yet.';

  String get walletPurchasesUnavailableMessage =>
      'Coin purchases are not available right now. Please try again later.';

  String get walletPurchasesUnavailableTitle => 'Purchases unavailable';

  String get walletScreenEyebrow => 'COIN WALLET';

  String get walletScreenSubtitle =>
      'Top up your calling balance. Payments are handled by Razorpay.';

  /// While the app does not know yet who handles payments.
  String get walletScreenSubtitleNeutral => 'Top up your calling balance.';

  String get walletScreenSubtitlePlay =>
      'Top up your calling balance. Payments are handled by Google Play.';

  String get walletScreenTitle => 'Buy calling coins';

  String get walletUnavailableTitle => 'Wallet unavailable';

  // English copy for wallet orders, host plans and Spotlight.
  String get hostPlansBadgeDefault => 'Default';
  String get hostPlansBadgePlan => 'Plan';
  String hostPlansCanChange(int count) =>
      'You can change your plan now. After a change, the next one is possible after $count ${count == 1 ? "day" : "days"}.';
  String hostPlansCardAria(Object name) => '$name plan';
  String hostPlansCardAriaCurrent(Object name) =>
      '$name plan, your current plan';
  String get hostPlansChangeFailed =>
      'Your plan could not be changed. Please try again.';
  String hostPlansChoose(Object name) => 'Choose $name';
  String hostPlansConfirmSwitch(Object name) => 'Switch to $name';
  String hostPlansConfirmText(
    Object chatCoins,
    Object chatMessages,
    Object audioCoins,
    Object videoCoins,
    Object date,
  ) =>
      'Members will pay $chatCoins coins per $chatMessages messages, $audioCoins coins per audio minute and $videoCoins coins per video minute. After switching, your next plan change is possible on $date.';
  String hostPlansConfirmTitle(Object name) => 'Switch to $name?';
  String get hostPlansContactCurrentFallback => 'my current plan';
  String get hostPlansContactMessage =>
      'I would like to request a change to my host plan.';
  String hostPlansContactMessageChange(Object current, Object requested) =>
      'I would like to change my host plan from $current to $requested.';
  String hostPlansContactMessageChangeDate(
    Object current,
    Object requested,
    Object date,
  ) =>
      'I would like to change my host plan from $current to $requested. My next change date is $date.';
  String hostPlansContactMessageDate(Object date) =>
      'I would like to request a change to my host plan. My next change date is $date.';
  String get hostPlansContactSubject => 'Host plan change request';
  String get hostPlansContactUs => 'Contact us';
  String get hostPlansCurrentPlan => 'Current plan';
  String get hostPlansDefaultTag => 'default';
  String get hostPlansEyebrow => 'YOUR EARNINGS';
  String get hostPlansInactiveText =>
      'Your account is not set up to earn from chats and calls yet. The LUVZY team turns this on; please contact us if you think this is a mistake.';
  String get hostPlansInactiveTitle => 'Earning is not active on your account';
  String get hostPlansInfo =>
      'Members pay in coins at your plan\'s rates. Your share is added to Earnings as ₹ after every chat pack and call minute; withdraw it from the Earnings page.';
  String get hostPlansInfoTitle => 'How earnings work';
  String hostPlansLockedNote(Object date) =>
      'Your next plan change is possible on $date. Need it sooner? Contact us.';
  String get hostPlansNoPlan => 'No plan';
  String get hostPlansNoneAvailable => 'No host plans are available right now.';
  String hostPlansNoticeSwitched(Object name) =>
      'You are now on the $name plan.';
  String hostPlansNoticeSwitchedWithDate(Object name, Object date) =>
      'You are now on the $name plan. You can change your plan again on $date.';
  String get hostPlansRateAudio => 'Audio call';
  String get hostPlansRateChat => 'Chat';
  String hostPlansRateChatValue(Object coins, Object messages) =>
      '$coins coins / $messages messages';
  String hostPlansRateCoinsPerMin(Object coins) => '$coins coins / min';
  String get hostPlansRateVideo => 'Video call';
  String hostPlansRateYouEarn(Object amount) => 'You earn $amount';
  String hostPlansRateYouEarnPerMin(Object amount) => 'You earn $amount / min';
  String get hostPlansSeeEarnings => 'See your earnings';
  String hostPlansSubtitlePercent(Object percent) =>
      'Choose what members pay to chat and call with you. You earn $percent of every chat pack and call minute.';
  String get hostPlansSubtitleShare =>
      'Choose what members pay to chat and call with you. You earn your share of every chat pack and call minute.';
  String hostPlansSwitchOn(Object date) => 'You can switch on $date.';
  String get hostPlansTitle => 'Host Plans';
  String get hostPlansUnavailableTitle => 'Host plans unavailable';
  String get hostPlansWaitText =>
      'Plans can be changed once per waiting period. If you need to change your plan sooner, send us a request and the LUVZY team will look at it.';
  String hostPlansWaitTitle(Object date) => 'You can switch plans on $date';
  String get hostPlansYourPlan => 'Your plan';
  String get spotlightActivate => 'Activate Spotlight';
  String get spotlightActivating => 'Activating…';
  String get spotlightIntroTitle => "Get featured on every girl's Home";
  String get spotlightIntroText =>
      "On the days you book, your profile is the Featured Spotlight on every girl's Home screen. Only one boy is featured each day, so book early.";
  String get spotlightHowItWorks => 'How it works';
  String get spotlightStepPickTitle => 'Pick your days';
  String get spotlightStepPickText =>
      'Tap a quick plan or choose free days in the calendar.';
  String get spotlightStepPayTitle => 'Pay with coins';
  String get spotlightStepPayText => 'You see the exact price before you pay.';
  String get spotlightStepShineTitle => 'Get noticed';
  String get spotlightStepShineText =>
      'Girls see you featured all day and can send you interest or chat with you.';
  String get spotlightEligibleNote =>
      'To be featured, your account must be active and verified, with a city on your profile.';
  String get spotlightPlansTitle => 'Quick plans';
  String get spotlightPlansHint => 'Tap a plan to pick the next free days.';
  String get spotlightPlanInARow => 'Days in a row';
  String spotlightPlanUnit(int count) => count == 1 ? 'day' : 'days';
  String get spotlightPlanSingle => 'Next free day';
  String get spotlightPlanUnavailable => 'Not available';
  String get spotlightOwnDaysTitle => 'Or pick your own days';
  String get spotlightOwnDaysHint => 'Tap free days to add or remove them.';
  String spotlightOwnDaysHintRate(Object rate) =>
      'Tap free days to add or remove them. Days that are not a plan cost $rate coins each.';
  String get spotlightLegendFree => 'Free';
  String get spotlightLegendPicked => 'Your pick';
  String get spotlightLegendTaken => 'Taken or closed';
  String spotlightBarPick(int count) =>
      'Pick at least $count ${count == 1 ? "day" : "days"}';
  String spotlightBarTotal(int count, Object coins) =>
      '$count ${count == 1 ? "day" : "days"} · $coins coins';
  String get spotlightGirlTitle => 'Picked by the LUVZY team';
  String get spotlightGirlTipsTitle => 'Improve your chances';
  String get spotlightGirlTipPhoto => 'Add a clear, recent profile photo';
  String get spotlightGirlTipVerify => 'Verify your profile';
  String get spotlightGirlTipCity => 'Set your city';
  String get spotlightGirlTipActive => 'Stay online and reply to messages';
  String get spotlightBackHome => 'Back to Home';
  String get spotlightBooked => 'Booked';
  String get spotlightBookingsDisabled =>
      'New Spotlight bookings are temporarily disabled.';
  String get spotlightCalculating => 'Calculating your price…';
  String get spotlightClearAll => 'Clear all';
  String spotlightCoinsAmount(Object coins) => '$coins coins';
  String spotlightConfirmText(int count) =>
      'You are about to feature your profile for $count ${count == 1 ? "day" : "days"}.';
  String get spotlightConfirmTitle => 'Activate Spotlight?';
  String get spotlightDayAvailable => 'Available';
  String get spotlightDayBlocked => 'Blocked';
  String get spotlightDayBooked => 'Booked';
  String get spotlightDayBookedHint => 'Shows who booked it';
  String get spotlightBookedByYou => 'You booked this day.';
  String spotlightBookedByName(String name) => 'Booked by $name';
  String get spotlightBookedByUnknown => 'This day is already booked.';
  String get spotlightDayPast => 'Past';
  String get spotlightDaySelected => 'Selected';
  String get spotlightDayUnavailable => 'Unavailable';
  String spotlightDurationDays(int count) =>
      '$count ${count == 1 ? "day" : "days"}';
  String get spotlightGetCoins => 'Get coins';
  String get spotlightGirlInfo =>
      "Each day the LUVZY team features one girl on every boy's Home. It's free, and it can't be bought.";
  String get spotlightHidden =>
      'Spotlight bookings are currently hidden. Your existing bookings remain available below.';
  String spotlightHistoryCharge(Object coins, Object status) =>
      '$coins coins · $status';
  String get spotlightHistoryEmpty => 'You have no Spotlight bookings yet.';
  String get spotlightHistoryEyebrow => 'HISTORY';
  String get spotlightHistoryFree => 'Chosen by LUVZY · Free';
  String get spotlightHistoryTitle => 'Your bookings';
  String spotlightInsufficientDetail(
    Object required,
    Object current,
    Object missing,
  ) => 'Required $required · Current $current · Missing $missing';
  String spotlightInsufficientRequired(Object required, Object balance) =>
      'Required $required · Current $balance';
  String get spotlightInsufficientTitle =>
      'Not enough coins to activate your Spotlight.';
  String spotlightLimitNote(int count) =>
      'You can select up to $count days. Remove a date to pick another.';
  String get spotlightLineBalance => 'Your balance';
  String get spotlightLineDiscount => 'You save';
  String get spotlightLineRemaining => 'Balance after';
  String get spotlightLineTotal => 'Total';
  String get spotlightLoading => 'Loading your profile and available dates…';
  String get spotlightNotEnoughCoins => 'Not enough coins';
  String get spotlightPaymentPaid => 'Paid';
  String get spotlightPaymentRefunded => 'Refunded';
  String spotlightRemoveDate(Object date) => 'Remove $date';
  String get spotlightStateActive => 'Active today';
  String get spotlightStateCancelled => 'Cancelled';
  String get spotlightStateCompleted => 'Completed';
  String get spotlightStateScheduled => 'Scheduled';
  String get spotlightSummaryTitle => 'Your Spotlight';
  String get spotlightTitle => 'Featured Spotlight';
  String get spotlightToday => 'Today';
  String get spotlightTopUpUnavailable =>
      'Coin top-up is not available in this account yet.';
  String get spotlightUnavailableTitle => 'Featured Spotlight unavailable';
  String get storiesStatusHidden => 'Hidden';
  String get storiesStatusRemoved => 'Removed';
  String get walletOrderStatusCreated => 'Awaiting payment';
  String get walletOrderStatusExpired => 'Expired';
  String get walletOrderStatusFailed => 'Failed';
  String get walletOrderStatusOther => 'Unknown';
  String get walletOrderStatusPaid => 'Paid';
  String get walletOrderStatusPartiallyRefunded => 'Partially refunded';
  String get walletOrderStatusProcessing => 'Processing';
  String get walletOrderStatusRefunded => 'Refunded';
  String walletOrderSummary(Object coins, Object amount) =>
      '$coins coins · $amount';
  String get walletOrdersEmptyMessage => 'You have no coin orders yet.';
  String get walletOrdersEmptyTitle => 'No coin orders';
  String get walletOrdersHeading => 'Coin order history';
  String get walletOrdersUnavailableTitle => 'Coin orders unavailable';
  // W2 random call action.
  String get randomCallStarting => 'Starting call…';
  String get randomCallStickyLabel => 'Start Random Call';
  // Random Call matchmaking page.
  String get randomMatchTitleLead => 'Finding an';
  String get randomMatchTitleAccent => 'available host...';
  String get randomMatchTitleNew => 'Finding someone new...';
  String get randomMatchLabel => 'Random Call';
  String get randomMatchSearching => 'Searching for online users...';
  String get randomMatchFewSeconds => 'This will just take a few seconds';
  String get randomMatchShuffling => 'Shuffling...';
  String get randomMatchWaiting => 'A host is available for a call.';
  String get randomMatchOnline => 'Online';
  String get randomMatchPaused => 'Paused';
  String get randomMatchPausedHint =>
      'Come back to continue. We check that they are still online first.';
  String get randomMatchConnecting => 'Connecting...';
  String get randomMatchShuffle => 'Shuffle';
  String get randomMatchCancel => 'Cancel';
  String get randomMatchAddCoins => 'Add coins';
  String get randomMatchViewPacks => 'View packs';
  String get randomMatchSheetTitle => 'Add coins to start this call';
  String randomMatchPersonAge(Object name, Object age) => '$name, $age';
  String randomMatchBalance(Object coins) => '$coins coins';
  String randomMatchNotEnough(Object required, Object balance) =>
      'Not enough coins (need $required, you have $balance).';
  String randomMatchNotEnoughNeed(Object required) =>
      'Not enough coins (need $required).';
  String get randomMatchNoHosts =>
      'No one is online right now. Try again in a moment.';
  String get randomMatchNoHostsSeenAll =>
      'You have seen everyone who is online right now. Try again to look from the start.';
  String get randomMatchTryAgain => 'Try again';
  String get randomMatchHostGone => 'They just became unavailable.';
  String get randomMatchFindElse => 'Find someone else';
  String get randomMatchNoConnection =>
      'No connection. Check your internet and try again.';
  String get randomMatchUnavailable =>
      'Random calls are unavailable right now.';
  String get randomMatchForbidden =>
      'Random calls are not available for this account.';
  String get randomMatchError => 'Something went wrong. Please try again.';
  String get randomMatchClose => 'Close';
  // W7b settings role links
  String get settingsLinkEarningsSubtitle =>
      'See your earnings and request a payout.';
  String get settingsLinkHostPlansSubtitle =>
      'Choose your plan and see what you earn from chats and calls.';
  String get settingsLinkSpotlightSubtitle =>
      'Feature your profile and get noticed by more people.';
  String get settingsLinkWalletSubtitle =>
      'Add coins to your wallet for calls, chats and more.';
  String get settingsLinkWalletTitle => 'Buy coins';
  String get storiesFilterAll => 'All Stories';
  String get storiesFilterFavourites => 'Favourites';
  String get storiesFilterGroupLabel => 'Filter stories';

  // Call summary and call rating.
  String commonRatingStars(Object count) {
    return count == 1 ? '1 star' : '$count stars';
  }

  String get callsSummaryEyebrow => 'CALL SUMMARY';
  String get callsSummaryHeading => 'Call ended';
  String get callsSummaryTypeVideo => 'Video call';
  String get callsSummaryTypeAudio => 'Audio call';
  String get callsSummaryDurationLabel => 'Talk time';
  String get callsSummarySpentLabel => 'Coins spent';
  String get callsSummaryEarnedLabel => 'You earned';
  String get callsSummaryBilledLabel => 'Billed';
  String get callsSummaryGiftsSentLabel => 'Gifts sent';
  String get callsSummaryDone => 'Done';

  String callsSummaryCoinsValue(Object coins) {
    return '$coins coins';
  }

  String callsSummaryBilledValue(Object minutes) {
    return minutes == 1 ? '1 minute' : '$minutes minutes';
  }

  String callsRatingTitle(Object name) {
    return 'How was your call with $name?';
  }

  String get callsRatingHint => 'Tap a star to rate the call.';
  String get callsRatingCommentLabel => 'Add a comment (optional)';
  String get callsRatingSubmit => 'Submit rating';
  String get callsRatingSkip => 'Skip';
  String get callsRatingThanks => 'Thanks for your rating.';

  // Host ratings page.
  String get ratingsEyebrow => 'MEMBER FEEDBACK';
  String get ratingsTitle => 'Your ratings';
  String get ratingsSubtitle => 'What members say after your calls.';
  String get ratingsLinkSubtitle => 'See what members say about your calls.';
  String get ratingsHistoryHeading => 'Recent ratings';
  String get ratingsNoAverage => 'No ratings yet';
  String get profileMyProfileRatingsTitle => 'Your ratings';
  String get profileMyProfileRatingsNone => 'No ratings yet';
  String profileMyProfileRatingsSummary(Object average, Object count) {
    return '★ $average · ${count == 1 ? '1 rating' : '$count ratings'}';
  }

  String get ratingsEmptyTitle => 'No ratings yet';
  String get ratingsEmptyMessage =>
      'Members can rate you after a call. Their ratings will show up here.';
  String get ratingsUnavailableTitle => 'Ratings unavailable';
  String get ratingsHostsOnlyTitle => 'Ratings are for hosts';
  String get ratingsHostsOnlyMessage =>
      'Only host accounts receive call ratings.';

  String ratingsAverageLabel(Object average) {
    return '$average out of 5 stars';
  }

  String ratingsTotal(Object count) {
    return count == 1 ? '1 rating' : '$count ratings';
  }

  String ratingsDistributionRow(Object stars, Object count) {
    return '${commonRatingStars(stars)}: ${ratingsTotal(count)}';
  }

  String ratingsRowLabel(Object name, Object stars) {
    return '$name rated ${commonRatingStars(stars)}';
  }

  String ratingsCallMeta(Object type, Object duration) {
    return '$type · $duration';
  }

  // Referrals (boys only).
  String get referralsTitle => 'Invite friends';
  String get referralsEyebrow => 'REFERRALS';
  String get referralsSubtitle => 'Share your code and earn bonus coins.';
  String get referralsLinkSubtitle => 'Share your code and earn bonus coins.';
  String get referralsHowTitle => 'How it works';
  String referralsHowBody(Object amount, Object coins) {
    return 'Share your code or link. A friend signs up as a new member with your code. When your friend has spent $amount on coins, you get $coins bonus coins after our team approves the reward.';
  }

  String get referralsYourCode => 'Your code';
  String get referralsCopyCode => 'Copy code';
  String get referralsCopyLink => 'Copy link';
  String get referralsCopied => 'Copied';
  String get referralsQrLabel => 'QR code for your invite link';
  String get referralsQrHint => 'Your friend can scan this to open your link.';
  String referralsTotals(Object invited, Object qualified, Object coins) {
    return '$invited invited · $qualified rewarded · $coins coins earned';
  }

  String get referralsFriendsHeading => 'Your friends';
  String get referralsRewardsHeading => 'Rewards';
  String referralsSpent(Object spent, Object target) {
    return 'Spent $spent of $target';
  }

  String referralsProgressLabel(Object name, Object spent, Object target) {
    return '$name. Spent $spent of $target';
  }

  String referralsRewardCoins(Object coins) {
    return '+$coins coins';
  }

  String get referralsStatusInProgress => 'In progress';
  String get referralsStatusRewardEarned => 'Reward earned';
  String get referralsStatusUnderReview => 'Under review';
  String get referralsStatusNotEligible => 'Not approved';
  String get referralsRewardNotApprovedNote =>
      'Contact support if you have questions.';
  String get referralsStatusReversed => 'Reversed';
  String get referralsEmptyTitle => 'No friends yet';
  String get referralsEmptyMessage =>
      'Friends who join with your code will show up here.';
  String get referralsUnavailableTitle => 'Invite friends unavailable';
  String get referralsBoysOnlyTitle => 'Invites are for members';
  String get referralsBoysOnlyMessage =>
      'Only member accounts can invite friends.';
  String get registrationFormReferralCode => 'Referral code (optional)';

  // ---- App status (maintenance, migration, version gate) ----
  String get appStatusMaintenanceTitle => 'We will be right back';
  String get appStatusMaintenanceMessage =>
      'LUVZY is down for maintenance. Please check back in a little while.';
  String get appStatusLogOut => 'Log out';
  String get appStatusMigrationTitle => 'We have moved to a new app';
  String appStatusMigrationMessage(String appName) =>
      'Please install $appName to keep using LUVZY.';
  String get appStatusMigrationMessageGeneric =>
      'Please install the new LUVZY app to keep using it.';
  String appStatusMigrationNewApp(String appName) => 'New app: $appName';
  String get appStatusInstallNewApp => 'Install new app';
  String get appStatusUpdateRequiredTitle => 'Update required';
  String get appStatusUpdateRequiredMessage =>
      'This version of LUVZY is no longer supported. Please update to continue.';
  String get appStatusOptionalUpdateTitle => 'Update available';
  String appStatusOptionalUpdateMessage(String version) =>
      'LUVZY $version is available with the latest improvements.';
  String get appStatusOptionalUpdateMessageGeneric =>
      'A new version of LUVZY is available with the latest improvements.';
  String get appStatusUpdateNow => 'Update now';
  String get appStatusLater => 'Later';
  String get appStatusStoreUnavailable =>
      'The store could not be opened. Please try again.';

  String get ageGateConfirmEyebrow => 'Age check';
  String get ageGateConfirmTitle => 'Confirm your date of birth';
  String get ageGateConfirmSubtitle =>
      'LUVZY is only for adults. Enter your real date of birth to continue.';
  String get ageGateConfirmAction => 'Confirm and continue';
  String get ageGateRestrictedTitle => 'LUVZY is for adults 18+ only';
  String get ageGateRestrictedMessage =>
      'The date of birth on this account is under 18, so LUVZY is locked. If this is a mistake, contact our team.';
  String get ageGateRestrictedHostNote =>
      'Your recorded earnings are kept. Withdrawals are on hold while our team reviews your account. Contact support to start the review.';
}
