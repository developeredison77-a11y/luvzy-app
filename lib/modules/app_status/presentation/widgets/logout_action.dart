import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/text/text.dart';
import '../../../../shared/style/app_colors.dart';
import '../../../../shared/style/text_styles.dart';
import '../../gate/presentation/bloc/app_status_bloc.dart';
import '../../gate/presentation/bloc/app_status_event.dart';

/// The only way out of a block page: signs the member out.
class LogoutAction extends StatelessWidget {
  const LogoutAction({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () =>
        context.read<AppStatusBloc>().add(const AppStatusLogoutRequested()),
    style: TextButton.styleFrom(
      foregroundColor: AppColors.of(context).textMuted,
      textStyle: Styles.quicksand14SemiBold,
      minimumSize: const Size.fromHeight(44),
    ),
    child: Text(appText.appStatusLogOut),
  );
}
