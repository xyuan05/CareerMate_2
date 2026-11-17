import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/auth_layout.dart';
import '../../core/widgets/feedback_widgets.dart';
import '../../core/widgets/loading_overlay.dart';
import '../../providers/app_state.dart';

/// FR03: requests a password-reset email through Supabase Auth.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with BusyStateMixin {
  final _email = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final app = context.read<AppState>();
    await runBusy('Sending reset link…', () async {
      await app.sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      visible: busy,
      message: busyMessage,
      child: Form(
        key: _formKey,
        child: AuthLayout(
          showBack: true,
          title: 'Forgot password?',
          subtitle:
              'Enter your registered email address and we will send you '
              'instructions to reset your password.',
          children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: Validators.email,
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: busy ? null : _submit,
                child: const Text('Send Reset Link'),
              ),
            ),
            if (_sent) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.mark_email_read_outlined,
                      color: AppColors.success,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'If an account exists for this email, a password-reset '
                        'link has been sent. Open it on this phone to set a new '
                        'password. Please also check your spam folder.',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
