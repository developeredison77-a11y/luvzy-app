import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import 'package:luvzy_app/modules/spotlight/spotlight_module.dart';

const _boy = Account(id: 1, name: 'Aarav', role: Account.roleBoy);
const _girl = Account(id: 2, name: 'Ananya', role: Account.roleGirl);

void main() {
  group('spotlightRedirect', () {
    test('sends a girl home from the Spotlight page', () {
      expect(
        spotlightRedirect(
          const AuthGateActive(account: _girl),
          AppRoutes.spotlight,
        ),
        AppRoutes.home,
      );
      expect(
        spotlightRedirect(
          const AuthGateHostTermsRequired(_girl, currentVersion: '2'),
          AppRoutes.spotlight,
        ),
        AppRoutes.home,
      );
    });

    test('lets a boy open the Spotlight page', () {
      expect(
        spotlightRedirect(
          const AuthGateActive(account: _boy),
          AppRoutes.spotlight,
        ),
        isNull,
      );
    });

    test('does nothing while the account is unknown or on other pages', () {
      expect(
        spotlightRedirect(const AuthGateActive(), AppRoutes.spotlight),
        isNull,
      );
      expect(
        spotlightRedirect(const AuthGateChecking(), AppRoutes.spotlight),
        isNull,
      );
      expect(
        spotlightRedirect(const AuthGateActive(account: _girl), AppRoutes.home),
        isNull,
      );
    });
  });
}
