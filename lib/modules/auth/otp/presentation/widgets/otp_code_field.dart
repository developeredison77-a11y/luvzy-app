import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';

/// Six one-digit boxes for a verification code. Typing moves forward,
/// backspace on an empty box moves back, and a pasted code (or the
/// keyboard's one-time-code suggestion) fills the boxes from the one in
/// focus.
class OtpCodeField extends StatefulWidget {
  const OtpCodeField({
    required this.onChanged,
    this.onCompleted,
    this.enabled = true,
    this.length = 6,
    super.key,
  });

  /// The digits entered so far, in order.
  final ValueChanged<String> onChanged;

  /// All boxes are filled.
  final ValueChanged<String>? onCompleted;
  final bool enabled;
  final int length;

  @override
  State<OtpCodeField> createState() => OtpCodeFieldState();
}

class OtpCodeFieldState extends State<OtpCodeField> {
  late final List<TextEditingController> _controllers = List.generate(
    widget.length,
    (_) => TextEditingController(),
  );
  late final List<FocusNode> _nodes = List.generate(
    widget.length,
    (_) => FocusNode(),
  );

  String get code => _controllers.map((c) => c.text).join();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) _nodes.first.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// Empties every box and focuses the first.
  void clear() {
    for (final controller in _controllers) {
      controller.clear();
    }
    _nodes.first.requestFocus();
    widget.onChanged('');
  }

  /// Sets every box from [value] (its digits, up to the length) and reports
  /// the change.
  void fill(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    for (var index = 0; index < widget.length; index++) {
      final digit = index < digits.length ? digits[index] : '';
      _controllers[index].value = TextEditingValue(
        text: digit,
        selection: TextSelection.collapsed(offset: digit.length),
      );
    }
    _nodes[(digits.length - 1).clamp(0, widget.length - 1)].requestFocus();
    final current = code;
    widget.onChanged(current);
    if (current.length == widget.length) widget.onCompleted?.call(current);
  }

  void _onChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      // A paste or autofill: spread it over this box and the next ones.
      var position = index;
      for (final digit in digits.split('').take(widget.length - index)) {
        _controllers[position].value = TextEditingValue(
          text: digit,
          selection: const TextSelection.collapsed(offset: 1),
        );
        position++;
      }
      _nodes[(position - 1).clamp(0, widget.length - 1)].requestFocus();
    } else {
      final controller = _controllers[index];
      if (controller.text != digits) {
        controller.value = TextEditingValue(
          text: digits,
          selection: TextSelection.collapsed(offset: digits.length),
        );
      }
      if (digits.isNotEmpty && index < widget.length - 1) {
        _nodes[index + 1].requestFocus();
      } else if (digits.isEmpty && index > 0) {
        _nodes[index - 1].requestFocus();
      }
    }
    final current = code;
    widget.onChanged(current);
    if (current.length == widget.length) widget.onCompleted?.call(current);
  }

  KeyEventResult _onKey(int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        _controllers[index].text.isEmpty &&
        index > 0) {
      _controllers[index - 1].clear();
      _nodes[index - 1].requestFocus();
      widget.onChanged(code);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = appText;
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = 8.0;
        final size =
            ((constraints.maxWidth - gap * (widget.length - 1)) / widget.length)
                .clamp(AppDimens.minTapTarget - 8, 60.0);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var index = 0; index < widget.length; index++) ...[
              if (index > 0) SizedBox(width: gap),
              SizedBox(
                width: size,
                height: size + 8,
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: (_, event) => _onKey(index, event),
                  child: Semantics(
                    label: l10n.authOtpDigitLabel(index + 1),
                    textField: true,
                    child: TextField(
                      controller: _controllers[index],
                      focusNode: _nodes[index],
                      enabled: widget.enabled,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      textInputAction: index == widget.length - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      autofillHints: index == 0
                          ? const [AutofillHints.oneTimeCode]
                          : null,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: Styles.quicksand22Bold.copyWith(
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        contentPadding: EdgeInsets.zero,
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppDimens.fieldRadius,
                          ),
                          borderSide: const BorderSide(
                            color: Palette.violet,
                            width: 2,
                          ),
                        ),
                      ),
                      onChanged: (value) => _onChanged(index, value),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
