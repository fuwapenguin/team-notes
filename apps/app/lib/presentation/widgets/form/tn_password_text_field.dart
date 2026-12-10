import 'package:material_ui/material_ui.dart';
import 'package:team_notes/domain/user/tn_user.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/widgets/form/tn_text_field.dart';

/// The eye lives in [TnTextField]'s password path, per field, so one field's eye never reveals another.
class TnPasswordTextField extends StatelessWidget {
  const TnPasswordTextField({
    super.key,
    this.label,
    this.controller,
    this.validateMinLength = true,
    this.validator,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
  });

  final String? label;
  final TextEditingController? controller;

  /// Off on sign-in: an existing password is Firebase's to judge.
  final bool validateMinLength;

  final String? Function(String value)? validator;
  final TextInputAction? textInputAction;
  final void Function(String)? onSubmitted;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    return TnTextField(
      label: label ?? context.loc.passwordLabel,
      controller: controller,
      isPassword: true,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      autofillHints: autofillHints,
      validator: (value) {
        if (validateMinLength && value.length < UserLimits.passwordMinLength) return context.loc.passwordTooShort(UserLimits.passwordMinLength);
        return validator?.call(value);
      },
    );
  }
}
