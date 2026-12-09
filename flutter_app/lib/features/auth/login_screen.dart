import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/kisan_logo.dart';
import '../../providers/app_state.dart';
import '../../services/api_client.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  final AppState appState;
  const LoginScreen({super.key, required this.appState});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMsg;

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _errorMsg = null;
    });
    try {
      final result = await widget.appState.api.login(
        identifier: _identifierCtrl.text.trim(),
        password: _passwordCtrl.text,
      );
      await widget.appState.onLoginSuccess(result);
    } on ApiException catch (e) {
      setState(() => _errorMsg = e.message);
    } catch (e) {
      setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _openSignup() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SignupScreen(appState: widget.appState)),
    );
  }

  Future<void> _openForgotPasswordDialog() async {
    final emailCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your registered email address to receive a password reset link.',
              style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.email_outlined),
                hintText: 'Email Address',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final email = emailCtrl.text.trim();
              if (email.isEmpty || !email.contains('@')) return;
              Navigator.pop(ctx);
              try {
                await widget.appState.api.forgotPassword(email);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password reset instructions sent if the email is registered.')),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
              }
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
            child: const Text('Send Link'),
          ),
        ],
      ),
    );
  }

  Future<void> _openOtpDialog() async {
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    bool otpSent = false;
    bool busy = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Continue with OTP'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                enabled: !otpSent,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.phone_android_rounded),
                  hintText: '10-digit Mobile Number',
                ),
              ),
              if (otpSent) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.sms_outlined),
                    hintText: 'Enter 6-digit OTP',
                  ),
                ),
              ],
              if (dialogError != null) ...[
                const SizedBox(height: 8),
                Text(dialogError!, style: const TextStyle(color: AppColors.errorRed, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() {
                        busy = true;
                        dialogError = null;
                      });
                      try {
                        if (!otpSent) {
                          await widget.appState.api.sendOtp(phoneCtrl.text.trim());
                          setDialogState(() => otpSent = true);
                        } else {
                          final res = await widget.appState.api.verifyOtp(
                            phone: phoneCtrl.text.trim(),
                            token: otpCtrl.text.trim(),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          await widget.appState.onLoginSuccess(res);
                        }
                      } catch (e) {
                        setDialogState(() => dialogError = e.toString());
                      } finally {
                        if (ctx.mounted) setDialogState(() => busy = false);
                      }
                    },
              style: ElevatedButton.styleFrom(minimumSize: const Size(120, 42)),
              child: Text(busy ? 'Please wait...' : (otpSent ? 'Verify OTP' : 'Send OTP')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightGreen,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 20),
              const KisanBrandLockup(centered: true, emblemSize: 54),
              const SizedBox(height: 18),
              const Text(
                'Welcome Back, Farmer!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryText,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "Let's continue your farming journey",
                style: TextStyle(fontSize: 14, color: AppColors.secondaryText),
              ),
              const SizedBox(height: 16),
              // Subtle rural hills horizon band matching the Login reference
              SizedBox(
                height: 56,
                width: double.infinity,
                child: CustomPaint(painter: _RuralHorizonPainter()),
              ),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.border),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_errorMsg != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: AppColors.errorBackground,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.errorRed.withOpacity(0.35)),
                          ),
                          child: Text(
                            _errorMsg!,
                            style: const TextStyle(color: AppColors.errorRed, fontSize: 12.5),
                          ),
                        ),
                      ],
                      TextFormField(
                        controller: _identifierCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.phone_rounded, color: AppColors.primaryText, size: 20),
                          hintText: 'Phone Number or Email',
                        ),
                        validator: (val) {
                          if (val == null || val.trim().length < 5) {
                            return 'Enter your registered phone number or email';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        onFieldSubmitted: (_) => _submitLogin(),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.lock_rounded, color: AppColors.primaryText, size: 20),
                          hintText: 'Password',
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              color: AppColors.secondaryText,
                              size: 20,
                            ),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: (val) {
                          if (val == null || val.isEmpty) return 'Enter your password';
                          return null;
                        },
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _openForgotPasswordDialog,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.darkGreen,
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          ),
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _isSubmitting ? null : _submitLogin,
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('Login'),
                                  SizedBox(width: 8),
                                  Icon(Icons.arrow_forward_rounded, size: 18),
                                ],
                              ),
                      ),
                      const SizedBox(height: 14),
                      const Row(
                        children: [
                          Expanded(child: Divider()),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Text('or', style: TextStyle(color: AppColors.secondaryText, fontSize: 13)),
                          ),
                          Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: _isSubmitting ? null : _openOtpDialog,
                        icon: const Icon(Icons.smartphone_rounded, size: 18),
                        label: const Text('Continue with OTP'),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "Don't have an account? ",
                            style: TextStyle(fontSize: 13.5, color: AppColors.primaryText),
                          ),
                          GestureDetector(
                            onTap: _openSignup,
                            child: const Text(
                              'Sign Up',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuralHorizonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final backHill = Paint()..color = AppColors.primaryGreen.withOpacity(0.25);
    final frontHill = Paint()..color = AppColors.primaryGreen.withOpacity(0.45);

    final p1 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.55)
      ..quadraticBezierTo(size.width * 0.3, size.height * 0.1, size.width * 0.65, size.height * 0.45)
      ..quadraticBezierTo(size.width * 0.85, size.height * 0.65, size.width, size.height * 0.35)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p1, backHill);

    final p2 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.72)
      ..quadraticBezierTo(size.width * 0.28, size.height * 0.42, size.width * 0.6, size.height * 0.72)
      ..quadraticBezierTo(size.width * 0.85, size.height * 0.9, size.width, size.height * 0.62)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p2, frontHill);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
