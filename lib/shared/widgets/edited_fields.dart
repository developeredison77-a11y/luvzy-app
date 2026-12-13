import 'package:flutter/widgets.dart';

/// Hides a form field's client-side validation message the moment the member
/// edits that field, leaving every other field's message in place. A new
/// submit validates everything again.
///
/// Wire a field with `key: fields.key(name)`, `validator: fields.guard(name,
/// check)` and `onChanged: (_) => fields.edited(name)`; call [reset] right
/// before `Form.validate()` on submit.
class EditedFields {
  final _keys = <String, GlobalKey<FormFieldState<String>>>{};
  final _edited = <String>{};

  GlobalKey<FormFieldState<String>> key(String field) =>
      _keys.putIfAbsent(field, GlobalKey<FormFieldState<String>>.new);

  /// [check] unless the field was edited since the last [reset].
  FormFieldValidator<String> guard(
    String field,
    FormFieldValidator<String> check,
  ) =>
      (value) => _edited.contains(field) ? null : check(value);

  /// The member changed [field]: drop its validation message now. True when
  /// this is the first edit since the last [reset], so a page that shows a
  /// server message through [visible] only needs to rebuild then.
  bool edited(String field) {
    final first = _edited.add(field);
    _keys[field]?.currentState?.validate();
    return first;
  }

  /// [message] (a server or state-held error), or null once [field] was
  /// edited since the last [reset].
  String? visible(String field, String? message) =>
      _edited.contains(field) ? null : message;

  void reset() => _edited.clear();
}
