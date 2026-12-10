import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/form_scaffold.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/password_field.dart';
import '../../auth/presentation/widgets/auth_widgets.dart';
import '../data/profile_repository_impl.dart';

/// Change your own password (member and admin). The server re-checks the
/// current password; Google-only accounts get its explanatory message.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(profileRepositoryProvider).changePassword(currentPassword: _current.text, newPassword: _new.text);
      if (!mounted) return;
      context.showSnack(tr('Password changed.'));
      context.pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormScaffold(
      title: tr('Change password'),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PasswordField(
                controller: _current,
                label: tr('Current password'),
                enabled: !_saving,
                autofillHints: const [AutofillHints.password],
                validator: (v) => (v ?? '').isEmpty ? tr('Enter your current password') : null,
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _new,
                label: tr('New password'),
                enabled: !_saving,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) {
                  final e = Validators.strongPassword(v);
                  if (e != null) return tr(e);
                  return v == _current.text ? tr('The new password must be different from the current one') : null;
                },
                onChanged: (_) => setState(() {}),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _new,
                builder: (_, value, _) => PasswordChecklist(password: value.text),
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _confirm,
                label: tr('Confirm new password'),
                enabled: !_saving,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                validator: (v) => Validators.confirmPassword(v, _new.text),
                onFieldSubmitted: (_) => _save(),
              ),
            ],
          ),
        ),
        if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(message: _error!)],
        const SizedBox(height: 20),
        LoadingButton(label: tr('Change password'), loading: _saving, onPressed: _save),
      ],
    );
  }
}
