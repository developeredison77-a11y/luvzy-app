import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/data/models/account_model.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/registration.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import 'package:luvzy_app/modules/referrals/data/models/referrals_models.dart';
import 'package:luvzy_app/modules/referrals/domain/entities/referral_summary.dart';
import 'package:luvzy_app/modules/referrals/referrals_module.dart';

import '../../fakes/referrals/referrals_kit.dart';

const _boy = Account(id: 1, name: 'Aarav', role: Account.roleBoy);
const _girl = Account(id: 2, name: 'Ananya', role: Account.roleGirl);

Registration _registration(String type, String? code) => Registration(
  phone: '+919999999999',
  challengeId: 'c1',
  registrationToken: 't',
  name: 'Asha',
  city: 'Kochi',
  accountType: type,
  dateOfBirth: DateTime(2000, 1, 2),
  adultConsent: true,
  referralCode: code,
);

void main() {
  test('parses the summary: code, qr, program, totals, friends, rewards', () {
    final summary = ReferralsModels.summary(
      referralSummaryJson(
        friends: [
          referralFriendJson(1, status: 'reward_earned', percent: 100),
          referralFriendJson(2, status: 'under_review'),
          referralFriendJson(3, status: 'not_eligible'),
          referralFriendJson(4, status: 'reversed'),
          referralFriendJson(5, status: 'something_new'),
        ],
        rewards: [
          {
            'id': 5,
            'referral_id': 1,
            'name': 'Friend 1 K.',
            'coins': 500,
            'status': 'credited',
            'at': '2026-12-12T10:00:00+05:30',
          },
        ],
      ),
    );
    expect(summary.code, '7K3M9QXD');
    expect(summary.shareUrl, 'https://luvzy.test/register?ref=7K3M9QXD');
    expect(summary.qr.size, 5);
    expect(summary.qr.isValid, isTrue);
    expect(summary.thresholdMinor, 50000);
    expect(summary.rewardCoins, 500);
    expect(summary.invited, 3);
    expect(summary.qualified, 1);
    expect(summary.coinsEarned, 500);
    expect(summary.items.map((f) => f.status), [
      ReferralStatus.rewardEarned,
      ReferralStatus.underReview,
      ReferralStatus.notEligible,
      ReferralStatus.reversed,
      ReferralStatus.inProgress,
    ]);
    expect(summary.items.first.progressPercent, 100);
    expect(summary.rewards.single.coins, 500);
    expect(summary.currentPage, 1);
    expect(summary.lastPage, 1);
  });

  test('a malformed qr is not drawn', () {
    expect(const ReferralQr(size: 3, rows: ['000']).isValid, isFalse);
    expect(const ReferralQr(size: 0, rows: []).isValid, isFalse);
  });

  group('referralsRedirect', () {
    test('sends a host home, leaves a boy and other pages alone', () {
      expect(
        referralsRedirect(
          const AuthGateActive(account: _girl),
          AppRoutes.referrals,
        ),
        AppRoutes.home,
      );
      expect(
        referralsRedirect(
          const AuthGateActive(account: _boy),
          AppRoutes.referrals,
        ),
        isNull,
      );
      expect(
        referralsRedirect(const AuthGateActive(), AppRoutes.referrals),
        isNull,
      );
      expect(
        referralsRedirect(const AuthGateActive(account: _girl), AppRoutes.home),
        isNull,
      );
    });
  });

  group('registration body', () {
    test('sends a trimmed uppercase code for a boy only', () {
      expect(
        AccountModel.registrationBody(
          _registration('boy', ' 7k3m9qxd '),
        )['referral_code'],
        '7K3M9QXD',
      );
    });

    test('leaves it out for a girl, an empty or a missing code', () {
      for (final registration in [
        _registration('girl', '7K3M9QXD'),
        _registration('boy', '   '),
        _registration('boy', null),
      ]) {
        expect(
          AccountModel.registrationBody(
            registration,
          ).containsKey('referral_code'),
          isFalse,
        );
      }
    });
  });
}
