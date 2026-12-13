import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import 'package:luvzy_app/modules/earnings/earnings_module.dart';
import 'package:luvzy_app/modules/ratings/ratings_module.dart';

const _boy = Account(id: 1, name: 'Aarav', role: Account.roleBoy);
const _girl = Account(id: 2, name: 'Ananya', role: Account.roleGirl);

void main() {
  const paths = [
    AppRoutes.earnings,
    AppRoutes.withdraw,
    AppRoutes.payoutAccount,
  ];

  group('earningsRedirect', () {
    test('sends a boy home from every earnings page', () {
      for (final path in paths) {
        expect(
          earningsRedirect(const AuthGateActive(account: _boy), path),
          AppRoutes.home,
          reason: path,
        );
      }
    });

    test('leaves a host alone, also before accepting the host terms', () {
      for (final path in paths) {
        expect(
          earningsRedirect(const AuthGateActive(account: _girl), path),
          isNull,
        );
        expect(
          earningsRedirect(
            const AuthGateHostTermsRequired(_girl, currentVersion: '2'),
            path,
          ),
          isNull,
        );
      }
    });

    test('does nothing while the account is unknown or on other pages', () {
      expect(
        earningsRedirect(const AuthGateActive(), AppRoutes.earnings),
        isNull,
      );
      expect(
        earningsRedirect(const AuthGateChecking(), AppRoutes.earnings),
        isNull,
      );
      expect(
        earningsRedirect(const AuthGateActive(account: _boy), AppRoutes.home),
        isNull,
      );
    });
  });

  group('ratingsRedirect', () {
    test('sends a boy home, leaves a host and other pages alone', () {
      expect(
        ratingsRedirect(const AuthGateActive(account: _boy), AppRoutes.ratings),
        AppRoutes.home,
      );
      expect(
        ratingsRedirect(
          const AuthGateActive(account: _girl),
          AppRoutes.ratings,
        ),
        isNull,
      );
      expect(
        ratingsRedirect(const AuthGateActive(), AppRoutes.ratings),
        isNull,
      );
      expect(
        ratingsRedirect(const AuthGateActive(account: _boy), AppRoutes.home),
        isNull,
      );
    });
  });
}
