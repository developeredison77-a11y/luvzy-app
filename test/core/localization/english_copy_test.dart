import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';

void main() {
  test('English plurals preserve zero, singular and plural forms', () {
    expect(appText.chatThreadMessagesLeft(0), '0 messages left');
    expect(appText.chatThreadMessagesLeft(1), '1 message left');
    expect(appText.chatThreadMessagesLeft(2), '2 messages left');
    expect(appText.discoveryActiveHeading(0), '0 members online now');
    expect(appText.discoveryActiveHeading(1), '1 member online now');
    expect(appText.discoveryActiveHeading(2), '2 members online now');
    expect(appText.storiesCommentsViewReplies(0), 'View 0 replies');
    expect(appText.storiesCommentsViewReplies(1), 'View 1 reply');
    expect(appText.storiesCommentsViewReplies(2), 'View 2 replies');
    expect(appText.supportUnreadReplies(0), '0 unread replies');
    expect(appText.supportUnreadReplies(1), '1 unread reply');
    expect(appText.supportUnreadReplies(2), '2 unread replies');
    expect(appText.profileMyProfileAge(0), '0 years');
    expect(appText.profileMyProfileAge(1), '1 year');
    expect(appText.profileMyProfileAge(2), '2 years');
    expect(appText.callsListActiveCount(0), '0 active');
    expect(appText.callsListActiveCount(1), '1 active');
    expect(appText.callsListActiveCount(2), '2 active');
    expect(
      appText.chatBannerLowMessage(0, 'Alex'),
      'Only 0 messages left with Alex.',
    );
    expect(
      appText.chatBannerLowMessage(1, 'Alex'),
      'Only 1 message left with Alex.',
    );
    expect(
      appText.chatBannerLowMessage(2, 'Alex'),
      'Only 2 messages left with Alex.',
    );
  });

  test('typed copy retains parameter order and interpolation', () {
    expect(
      appText.chatBannerOfferMessage(40, 10, 20, 'Alex'),
      'Get 20 more messages with Alex for 10 coins. You have 40 coins.',
    );
    expect(appText.authOtpDigitLabel(3), 'Digit 3 of 6');
    expect(appText.localeName, 'en');
  });
}
