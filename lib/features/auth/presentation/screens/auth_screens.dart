import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/utils/validators.dart';
import '../../../legal/data/legal_models.dart';
import '../../../legal/presentation/screens/legal_screens.dart';
import '../../../profile/presentation/screens/profile_screens.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../../profile/presentation/state/profile_providers.dart';
import '../../../profile/presentation/widgets/date_of_birth_field.dart';
import '../../../session/session_controller.dart';
import '../../../profile/domain/entities/demo_state.dart';

/// Shows the one-time notice the session left for the signed-out screens (for
/// example "Your account is not active.") in the usual snackbar, then clears
/// it so it is announced once.
mixin _SessionNoticeMixin<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  @override
  void initState() {
    super.initState();
    ref.listenManual<String?>(
      sessionControllerProvider.select((session) => session.notice),
      (_, notice) {
        if (notice == null) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          showLocalMessage(context, notice);
          ref.read(sessionControllerProvider.notifier).clearNotice();
        });
      },
      fireImmediately: true,
    );
  }
}

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with _SessionNoticeMixin<WelcomeScreen> {
  late final VideoPlayerController _video;
  bool _videoReady = false;

  @override
  void initState() {
    super.initState();
    _video = VideoPlayerController.asset('assets/video/welcome.mp4')
      ..initialize()
          .then((_) {
            if (!mounted) return;
            setState(() => _videoReady = true);
            _video
              ..setLooping(true)
              ..setVolume(0)
              ..play();
          })
          .catchError((_) {});
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topRight,
          radius: 1.2,
          colors: [Color(0xFF241247), AppTokens.background],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Container(
                height: 72,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: const BoxDecoration(
                  color: Color(0xFF100B22),
                  border: Border(bottom: BorderSide(color: AppTokens.line)),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/luvzy_logo.png',
                      width: 116,
                      height: 34,
                      fit: BoxFit.contain,
                      alignment: AlignmentDirectional.centerStart,
                    ),
                    // The chip fills the width it is offered, so give it
                    // only what its text needs, at the end of the row.
                    const Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 12, 13, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Eyebrow(
                        EnglishText.instance.t(
                          'auth.eyebrow.connection_starts_here',
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x57472B71),
                        border: Border.all(color: const Color(0x4DC4A1FF)),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 13,
                            color: Color(0xFFD9C6F5),
                          ),
                          SizedBox(width: 5),
                          Text(
                            '18+',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFD9C6F5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 13),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/welcome_poster.jpg',
                          fit: BoxFit.cover,
                        ),
                        if (_videoReady)
                          FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: _video.value.size.width,
                              height: _video.value.size.height,
                              child: VideoPlayer(_video),
                            ),
                          ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Color(0xEB090618),
                                Color(0xAD100922),
                                Color(0x29110824),
                                Color(0x0D120727),
                              ],
                              stops: [0, .2, .54, 1],
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          start: 21,
                          end: 21,
                          bottom: 24,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(0x57342456),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: AppTokens.line),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.favorite_border,
                                        size: 15,
                                        color: Color(0xFFDEAFFF),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          EnglishText.instance.t(
                                            'auth.welcome.tagline',
                                          ),
                                          style: const TextStyle(
                                            color: Color(0xFFDEAFFF),
                                            fontWeight: FontWeight.w700,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Find your kind of spark.',
                                // Tight, heavy display type suits English
                                // only; other scripts need room for marks and
                                // a weight their system fonts really have.
                                style: EnglishText.instance.isEnglish
                                    ? const TextStyle(
                                        fontSize: 28,
                                        height: 1.08,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -1.5,
                                      )
                                    : const TextStyle(
                                        fontSize: 28,
                                        height: 1.3,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0,
                                      ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                'Meet people who share your vibe. Make the first hello feel effortless.',
                                style: const TextStyle(
                                  color: Color(0xFFE6DDF5),
                                  fontSize: 13,
                                  height: 1.52,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 12, 13, 0),
                child: Column(
                  children: [
                    _WelcomeButton(
                      onPressed: () => context.go(
                        AppRoutes.login,
                        extra: {'registrationIntent': true},
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Already have an account?',
                          style: const TextStyle(
                            color: Color(0xFFB9AFCA),
                            fontSize: 12,
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go(AppRoutes.login),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFEAB5FF),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Sign in',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        'For adults 18+ · A private, respectful space to connect',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF8B84A4),
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _WelcomeButton extends StatelessWidget {
  const _WelcomeButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Get started',
    child: SizedBox(
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(15),
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTokens.purple, AppTokens.violet, AppTokens.pink],
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: AppTokens.purple.withValues(alpha: .28),
                  blurRadius: 32,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            // At least 56 tall, and taller when a long translation wraps. The
            // text keeps clear of the arrow tile on both sides.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Stack(
                alignment: AlignmentDirectional.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 58,
                      vertical: 12,
                    ),
                    child: Text(
                      'Get started',
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: 8,
                    top: 7,
                    bottom: 7,
                    child: Container(
                      width: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.arrow_forward, size: 19),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class IndianMobileInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    if (digits.length > 10) digits = digits.substring(0, 10);

    final cursor = newValue.selection.extentOffset.clamp(0, digits.length);
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.registrationIntent = false});
  final bool registrationIntent;
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with _SessionNoticeMixin<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _otpControllers = List.generate(6, (_) => TextEditingController());
  final _otpFocusNodes = List.generate(6, (_) => FocusNode());
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  String? _notice;
  String? _challengeId;
  Map<String, List<String>> _fieldErrors = {};
  bool _busy = false;
  bool _otpRequested = false;
  bool _accountLink = false;

  String get _otpCode =>
      _otpControllers.map((controller) => controller.text).join();
  String get _maskedPhone {
    final digits = _phone.text.trim().replaceAll(RegExp(r'\D'), '');
    return '+91 •••••• ${digits.substring(digits.length - 4)}';
  }

  String? _fieldError(String field) {
    final messages = _fieldErrors[field];
    return messages == null || messages.isEmpty ? null : messages.first;
  }

  @override
  void dispose() {
    _phone.dispose();
    for (final controller in _otpControllers) {
      controller.dispose();
    }
    for (final focusNode in _otpFocusNodes) {
      focusNode.dispose();
    }
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearFieldError(String field) {
    if (!_fieldErrors.containsKey(field)) return;
    setState(() => _fieldErrors = {..._fieldErrors}..remove(field));
  }

  void _onOtpChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      var position = index;
      for (final digit in digits.split('').take(6 - index)) {
        _otpControllers[position]
          ..text = digit
          ..selection = const TextSelection.collapsed(offset: 1);
        position++;
      }
      FocusScope.of(
        context,
      ).requestFocus(_otpFocusNodes[(position - 1).clamp(0, 5)]);
    } else {
      final controller = _otpControllers[index];
      if (controller.text != digits) {
        controller
          ..text = digits
          ..selection = TextSelection.collapsed(offset: digits.length);
      }
      if (digits.isNotEmpty && index < 5) {
        FocusScope.of(context).requestFocus(_otpFocusNodes[index + 1]);
      } else if (digits.isEmpty && index > 0) {
        FocusScope.of(context).requestFocus(_otpFocusNodes[index - 1]);
      }
    }
    _clearFieldError('otp');
  }

  KeyEventResult _handleOtpKey(int index, FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        _otpControllers[index].text.isEmpty &&
        index > 0) {
      FocusScope.of(context).requestFocus(_otpFocusNodes[index - 1]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _clearOtp() {
    for (final controller in _otpControllers) {
      controller.clear();
    }
  }

  void _focusFirstOtpField() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _otpRequested) {
        FocusScope.of(context).requestFocus(_otpFocusNodes.first);
      }
    });
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
      _fieldErrors = {};
    });
    try {
      final api = ref.read(customerApiProvider);
      final phone = '+91${_phone.text.trim()}';
      if (!_otpRequested) {
        final result = _accountLink
            ? await api.requestPhoneLinkOtp(
                email: _email.text.trim().toLowerCase(),
                password: _password.text,
                phone: phone,
              )
            : await api.requestLoginOtp(phone: phone);
        setState(() {
          _challengeId = result['challenge_id'] as String?;
          _otpRequested = true;
          _notice = result['message'] as String?;
          _clearOtp();
        });
        _focusFirstOtpField();
        return;
      }
      final user = _accountLink
          ? await api.linkPhoneWithOtp(
              phone: phone,
              challengeId: _challengeId ?? '',
              otp: _otpCode,
            )
          : await api.loginWithOtp(
              phone: phone,
              challengeId: _challengeId ?? '',
              otp: _otpCode,
            );
      if (!_accountLink && user['registration_required'] == true) {
        if (mounted) {
          context.go(
            AppRoutes.register,
            extra: {
              'phone': phone,
              'challengeId': user['challenge_id'] ?? _challengeId,
              'registrationToken': user['registration_token'],
            },
          );
        }
        return;
      }
      ref
          .read(sessionControllerProvider.notifier)
          .markAuthenticated(user, contact: phone);
      ref.invalidate(notificationInboxProvider);
      if (mounted) context.go(AppRoutes.home);
    } on CustomerApiException catch (error) {
      if (mounted) {
        setState(() {
          _fieldErrors = error.fieldErrors;
          _error = error.fromApi && error.fieldErrors.isEmpty
              ? error.message
              : null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = EnglishText.instance;
    return Scaffold(
      body: SafeArea(
        child: PageScroll(
          children: [
            _AuthHeader(
              eyebrow: _otpRequested
                  ? 'Secure sign-in'
                  : widget.registrationIntent
                  ? 'Secure registration'
                  : 'Welcome back',
              title: _otpRequested
                  ? 'Enter verification code'
                  : _accountLink
                  ? 'Link your mobile number'
                  : widget.registrationIntent
                  ? 'Verify your mobile number'
                  : 'Sign in',
              subtitle: _otpRequested
                  ? l10n.t('auth.login.subtitle.otp', {'phone': _maskedPhone})
                  : _accountLink
                  ? 'Verify your existing account once to use mobile sign-in.'
                  : widget.registrationIntent
                  ? 'Verify your number first. If it is new to LUVZY, you will continue to profile setup.'
                  : 'Sign in securely with your mobile number.',
            ),
            Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_otpRequested && _notice != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        _notice!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTokens.muted),
                      ),
                    ),
                  if (_otpRequested) ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final boxSize = ((constraints.maxWidth - 50) / 6).clamp(
                          36.0,
                          60.0,
                        );
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(6, (index) {
                            final focusNode = _otpFocusNodes[index];
                            return SizedBox(
                              width: boxSize,
                              height: boxSize + 6,
                              child: Focus(
                                onKeyEvent: (node, event) =>
                                    _handleOtpKey(index, node, event),
                                child: TextField(
                                  controller: _otpControllers[index],
                                  focusNode: focusNode,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF201729),
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  autofillHints: index == 0
                                      ? const [AutofillHints.oneTimeCode]
                                      : null,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: EdgeInsets.zero,
                                    counterText: '',
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      borderSide: const BorderSide(
                                        color: Color(0xFF858397),
                                        width: 2,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      borderSide: const BorderSide(
                                        color: AppTokens.violet,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  onChanged: (value) =>
                                      _onOtpChanged(index, value),
                                ),
                              ),
                            );
                          }),
                        );
                      },
                    ),
                    if (_fieldError('otp') != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _fieldError('otp')!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppTokens.danger),
                        ),
                      ),
                  ],
                  if (!_otpRequested && _accountLink) ...[
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(
                        labelText: 'Email address',
                        hintText: 'you@example.com',
                        errorText: _fieldError('email'),
                      ),
                      onChanged: (_) => _clearFieldError('email'),
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: 'Current account password',
                        errorText: _fieldError('password'),
                      ),
                      onChanged: (_) => _clearFieldError('password'),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (!_otpRequested)
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      autofillHints: const [
                        AutofillHints.telephoneNumberNational,
                      ],
                      inputFormatters: [IndianMobileInputFormatter()],
                      decoration: InputDecoration(
                        labelText: 'Mobile number',
                        hintText: '10-digit mobile number',
                        prefixText: '+91 ',
                        errorText: _fieldError('phone'),
                      ),
                      onChanged: (_) => _clearFieldError('phone'),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppTokens.danger),
                      ),
                    ),
                  const SizedBox(height: 18),
                  GradientButton(
                    label: _busy
                        ? 'Please wait…'
                        : _otpRequested
                        ? _accountLink
                              ? 'Verify and link number'
                              : 'Verify and sign in'
                        : 'Send verification code',
                    onPressed: _busy ? null : _submit,
                  ),
                  if (_otpRequested) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _otpRequested = false;
                              _challengeId = null;
                              _notice = null;
                              _fieldErrors = {};
                            }),
                      child: Text('Change number'),
                    ),
                  ],
                ],
              ),
            ),
            if (!_otpRequested) const SizedBox(height: 14),
            if (!_otpRequested)
              Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _accountLink = !_accountLink;
                    _otpRequested = false;
                    _challengeId = null;
                    _notice = null;
                    _fieldErrors = {};
                  }),
                  child: Text(
                    _accountLink
                        ? 'Back to phone sign in'
                        : 'First time? Link an existing account',
                  ),
                ),
              ),
            if (!_otpRequested)
              Center(
                child: TextButton(
                  onPressed: () => context.go(
                    AppRoutes.login,
                    extra: {'registrationIntent': true},
                  ),
                  child: Text('New to LUVZY? Create an account'),
                ),
              ),
            if (!_otpRequested)
              StateNote(
                icon: Icons.lock_outline,
                title: 'Secure account access',
                message:
                    'Sign in with a verified mobile number and one-time code.',
              ),
          ],
        ),
      ),
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({
    super.key,
    this.phone,
    this.challengeId,
    this.registrationToken,
  });

  final String? phone;
  final String? challengeId;
  final String? registrationToken;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  DemoRole _role = DemoRole.boy;
  final _city = TextEditingController();
  late String _challengeId;
  late String _registrationToken;
  bool _agree = false;
  bool _notificationsEnabled = false;
  bool _busy = false;
  String? _error;
  Map<String, List<String>> _fieldErrors = {};

  String? _fieldError(String field) {
    final messages = _fieldErrors[field];
    return messages == null || messages.isEmpty ? null : messages.first;
  }

  void _clearFieldError(String field) {
    if (_fieldErrors.containsKey(field)) {
      setState(() => _fieldErrors = {..._fieldErrors}..remove(field));
    }
  }

  @override
  void initState() {
    super.initState();
    _challengeId = widget.challengeId ?? '';
    _registrationToken = widget.registrationToken ?? '';
    _phone.text = (widget.phone ?? '').replaceFirst(RegExp(r'^\+91'), '');
    if (_challengeId.isEmpty || _registrationToken.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(AppRoutes.login, extra: {'registrationIntent': true});
        }
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = {};
    });
    try {
      final phone = '+91${_phone.text.replaceAll(RegExp(r'\D'), '')}';
      final user = await ref.read(customerApiProvider).register({
        'phone': phone,
        'challenge_id': _challengeId,
        'registration_token': _registrationToken,
        'name': _name.text.trim(),
        'city': _city.text.trim(),
        'account_type': _role.name,
        'notifications_enabled': _notificationsEnabled,
        'adult_consent': _agree,
      });
      ref
          .read(demoControllerProvider.notifier)
          .register(
            name: _name.text,
            contact: phone,
            city: user['city']?.toString() ?? _city.text.trim(),
            role: _role,
          );
      ref
          .read(sessionControllerProvider.notifier)
          .markAuthenticated(user, contact: phone);
      ref.invalidate(notificationInboxProvider);
      if (mounted) context.go(AppRoutes.setup);
    } on CustomerApiException catch (error) {
      if (mounted) {
        setState(() {
          _fieldErrors = error.fieldErrors;
          _error = error.fromApi && error.fieldErrors.isEmpty
              ? error.message
              : null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_challengeId.isEmpty || _registrationToken.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final l10n = EnglishText.instance;
    return Scaffold(
      body: SafeArea(
        child: PageScroll(
          children: [
            _AuthHeader(
              eyebrow: 'Your connection starts here',
              title: 'Create account',
              subtitle:
                  'Your mobile number is verified. Finish your profile to continue.',
            ),
            Text(
              l10n.t('registration.form.phone_verified', {
                'phone': _phone.text,
              }),
              style: const TextStyle(color: AppTokens.muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Form(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Full name',
                      errorText: _fieldError('name'),
                    ),
                    onChanged: (_) => _clearFieldError('name'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _city,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'City',
                      errorText: _fieldError('city'),
                    ),
                    onChanged: (_) => _clearFieldError('city'),
                  ),
                  const SizedBox(height: 12),
                  const SizedBox(height: 16),
                  Text(
                    'Profile type',
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<DemoRole>(
                    segments: [
                      ButtonSegment(value: DemoRole.boy, label: Text('Boy')),
                      ButtonSegment(value: DemoRole.girl, label: Text('Girl')),
                    ],
                    selected: {_role},
                    onSelectionChanged: (value) =>
                        setState(() => _role = value.first),
                  ),
                  if (_fieldError('account_type') != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        _fieldError('account_type')!,
                        style: const TextStyle(
                          color: AppTokens.danger,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: _agree,
                    onChanged: (value) => setState(() {
                      _agree = value ?? false;
                      _clearFieldError('adult_consent');
                    }),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      'I confirm I am 18 or older and accept the Terms and Privacy Policy.',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 40),
                    child: Wrap(
                      children: [
                        TextButton(
                          onPressed: () =>
                              openLegalDocument(context, LegalDocument.terms),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: const Text('Read the Terms'),
                        ),
                        TextButton(
                          onPressed: () =>
                              openLegalDocument(context, LegalDocument.privacy),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: const Text('Read the Privacy Policy'),
                        ),
                      ],
                    ),
                  ),
                  if (_fieldError('adult_consent') != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 48),
                      child: Text(
                        _fieldError('adult_consent')!,
                        style: const TextStyle(
                          color: AppTokens.danger,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  CheckboxListTile(
                    value: _notificationsEnabled,
                    onChanged: (value) =>
                        setState(() => _notificationsEnabled = value ?? false),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      'Enable in-app notifications.',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppTokens.danger),
                      ),
                    ),
                  const SizedBox(height: 12),
                  GradientButton(
                    label: _busy ? 'Creating account…' : 'Create account',
                    onPressed: _busy ? null : _createAccount,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            StateNote(
              icon: Icons.lock_outline,
              title: 'Secure account creation',
              message:
                  'Your verified mobile number is protected by a short-lived, one-time registration token.',
            ),
          ],
        ),
      ),
    );
  }
}

class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});
  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  late final TextEditingController _bio;
  final _choices = profileInterestChoices;
  final Set<String> _selected = {};
  DateTime? _dateOfBirth;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bio = TextEditingController();
  }

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final dobError = validateAdultDate(_dateOfBirth);
    if (dobError != null) {
      setState(() => _error = dobError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final profile = await ref.read(myProfileProvider.future);
      await ref
          .read(myProfileProvider.notifier)
          .save(
            dateOfBirth: _dateOfBirth!,
            city: profile?.city ?? '',
            bio: _bio.text,
            occupation: profile?.occupation ?? '',
            interests: _selected.toList(),
          );
      if (mounted) context.go(AppRoutes.home);
    } on CustomerApiException catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error =
              error.fieldErrors['date_of_birth']?.first ??
              error.fieldErrors['city']?.first ??
              error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: PageScroll(
          children: [
            _AuthHeader(
              eyebrow: 'Your profile',
              title: 'Make it yours.',
              subtitle: 'Add a little about yourself, then start discovering.',
            ),
            DateOfBirthField(
              value: _dateOfBirth,
              errorText: _error,
              onChanged: (value) => setState(() {
                _dateOfBirth = value;
                _error = null;
              }),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _bio,
              maxLength: 500,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'A short introduction',
                hintText: 'What makes you, you?',
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Choose your interests',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _choices
                  .map(
                    (item) => FilterChip(
                      label: Text(item),
                      selected: _selected.contains(item),
                      onSelected: (value) => setState(
                        () => value
                            ? _selected.add(item)
                            : _selected.remove(item),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 24),
            GradientButton(
              label: _saving ? 'Saving…' : 'Start discovering',
              onPressed: _saving ? null : _finish,
            ),
            TextButton(
              onPressed: _saving ? null : () => context.go(AppRoutes.home),
              child: Text('Skip for now'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthHeader extends StatelessWidget {
  const _AuthHeader({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });
  final String eyebrow;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow),
        const SizedBox(height: 8),
        Text(title, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 7),
        Text(subtitle, style: const TextStyle(color: AppTokens.muted)),
      ],
    ),
  );
}
