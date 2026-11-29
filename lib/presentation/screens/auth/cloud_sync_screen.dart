import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/sync_service.dart';
import '../../components/app_button.dart';
import '../../providers/auth_provider.dart';
import '../../providers/sync_provider.dart';

class CloudSyncScreen extends ConsumerStatefulWidget {
  const CloudSyncScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const CloudSyncScreen());

  @override
  ConsumerState<CloudSyncScreen> createState() => _CloudSyncScreenState();
}

class _CloudSyncScreenState extends ConsumerState<CloudSyncScreen> {
  static const Color ink = Color(0xFF151713);
  static const Color canvas = Color(0xFFF6F7F3);
  static const Color lime = Color(0xFFB9F36B);
  static const Color muted = Color(0xFF858A80);
  static const Color border = Color(0xFFECEEE8);
  static const Color dangerRed = Color(0xFFB35B50);
  static const Color dangerBg = Color(0xFFFFF2EF);
  static const Color dangerBorder = Color(0xFFF2DDD7);

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  bool _isSignUp = false;
  bool _waitingForOtp = false;
  bool _isForgotPassword = false;
  bool _waitingForResetOtp = false;
  bool _obscurePassword = true;
  bool _obscureNewPassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final authNotifier = ref.read(authControllerProvider.notifier);

    setState(() {
      _errorMessage = null;
    });

    try {
      if (_isSignUp) {
        final res = await authNotifier.signUp(email: email, password: password);
        if (res.session == null) {
          setState(() {
            _waitingForOtp = true;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Verification code sent to your email!'),
              ),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Account created and verified!')),
            );
          }
        }
      } else {
        await authNotifier.signIn(email: email, password: password);
        _passwordController.clear();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Signed in successfully!')),
          );
        }
      }
    } catch (e) {
      final msg = formatAuthError(e);
      setState(() {
        _errorMessage = msg;
      });
      if (mounted) {
        if (msg.toLowerCase().contains('verify your email')) {
          setState(() {
            _waitingForOtp = true;
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: dangerRed,
          ),
        );
      }
    }
  }

  Future<void> _verifyOtp() async {
    if (!_otpFormKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final token = _otpController.text.trim();
    final authNotifier = ref.read(authControllerProvider.notifier);

    setState(() {
      _errorMessage = null;
    });

    try {
      await authNotifier.verifyOtp(email: email, token: token);
      setState(() {
        _waitingForOtp = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Email verified! Connected to cloud.')),
        );
      }
    } catch (e) {
      final msg = formatAuthError(e);
      setState(() {
        _errorMessage = msg;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: dangerRed,
          ),
        );
      }
    }
  }

  Future<void> _resendCode() async {
    final email = _emailController.text.trim();
    try {
      await ref.read(authControllerProvider.notifier).resendOtp(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A fresh verification code was sent to your email.')),
        );
      }
    } catch (e) {
      final msg = formatAuthError(e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: dangerRed),
        );
      }
    }
  }

  Future<void> _sendPasswordReset() async {
    if (_emailController.text.trim().isEmpty || !_emailController.text.contains('@')) {
      setState(() {
        _errorMessage = 'Please enter a valid email address.';
      });
      return;
    }

    final email = _emailController.text.trim();
    setState(() {
      _errorMessage = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).sendPasswordResetEmail(email: email);
      setState(() {
        _waitingForResetOtp = true;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset instructions sent to your email!')),
        );
      }
    } catch (e) {
      final msg = formatAuthError(e);
      setState(() {
        _errorMessage = msg;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: dangerRed),
        );
      }
    }
  }

  Future<void> _completePasswordReset() async {
    if (!_resetFormKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final token = _otpController.text.trim();
    final newPassword = _newPasswordController.text;

    setState(() {
      _errorMessage = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).resetPasswordWithOtp(
        email: email,
        token: token,
        newPassword: newPassword,
      );
      setState(() {
        _isForgotPassword = false;
        _waitingForResetOtp = false;
        _otpController.clear();
        _newPasswordController.clear();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated successfully! You are logged in.')),
        );
      }
    } catch (e) {
      final msg = formatAuthError(e);
      setState(() {
        _errorMessage = msg;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: dangerRed),
        );
      }
    }
  }

  void _confirmSignOut() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F3EE),
                  shape: BoxShape.circle,
                  border: Border.all(color: border),
                ),
                child: const Icon(Icons.logout_rounded, color: ink, size: 26),
              ),
              const SizedBox(height: 18),
              const Text(
                'Sign Out of Cloud?',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: ink,
                  fontSize: 20,
                  letterSpacing: -0.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Your local data will remain safe on your iPhone. Cloud syncing will pause until you sign in again.',
                style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ink,
                          side: const BorderSide(color: border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: dangerRed,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await ref.read(authControllerProvider.notifier).signOut();
                        },
                        child: const Text('Sign Out', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final syncState = ref.watch(syncNotifierProvider);
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (user != null) ...[
                      _buildLoggedInCard(context, user, syncState),
                      const SizedBox(height: 20),
                      _buildSyncDetailsCard(context, syncState),
                    ] else if (_waitingForOtp) ...[
                      _buildOtpForm(context, authState.isLoading),
                    ] else if (_isForgotPassword) ...[
                      _buildForgotPasswordForm(context, authState.isLoading),
                    ] else ...[
                      _buildLoggedOutHero(context),
                      const SizedBox(height: 20),
                      _buildAuthSegmentedControl(),
                      const SizedBox(height: 16),
                      _buildAuthForm(context, authState.isLoading),
                      const SizedBox(height: 24),
                      _buildFeaturesGrid(),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
      child: Row(
        children: [
          _iconButton(
            Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 14),
          const Text(
            'Cloud Account',
            style: TextStyle(
              color: ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconButton(IconData icon, {VoidCallback? onTap}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: border),
          ),
          child: Icon(icon, color: ink, size: 19),
        ),
      ),
    );
  }

  Widget _buildLoggedOutHero(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: lime,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.cloud_upload_rounded, color: ink, size: 28),
          ),
          const SizedBox(height: 16),
          const Text(
            'Connect Your Account',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: ink,
              letterSpacing: -0.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 7),
          const Text(
            'Sign in to your Alloc account to securely back up your financial records and access them seamlessly across your devices.',
            style: TextStyle(fontSize: 12, color: muted, height: 1.4),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildAuthSegmentedControl() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFECEEE8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _isSignUp = false;
                _errorMessage = null;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: !_isSignUp ? ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: !_isSignUp
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  'Sign In',
                  style: TextStyle(
                    color: !_isSignUp ? Colors.white : muted,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _isSignUp = true;
                _errorMessage = null;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: _isSignUp ? ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: _isSignUp
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  'Register',
                  style: TextStyle(
                    color: _isSignUp ? Colors.white : muted,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthForm(BuildContext context, bool isLoading) {
    return Form(
      key: _formKey,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: dangerBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: dangerBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: dangerRed, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: dangerRed, fontSize: 12, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: 'Email Address',
                labelStyle: const TextStyle(color: muted, fontSize: 13),
                prefixIcon: const Icon(Icons.email_outlined, color: muted, size: 20),
                filled: true,
                fillColor: canvas,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: ink, width: 1.5),
                ),
              ),
              validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: 'Password',
                labelStyle: const TextStyle(color: muted, fontSize: 13),
                prefixIcon: const Icon(Icons.lock_outline_rounded, color: muted, size: 20),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: muted,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
                filled: true,
                fillColor: canvas,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: ink, width: 1.5),
                ),
              ),
              validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
            ),
            if (!_isSignUp) ...[
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() {
                    _isForgotPassword = true;
                    _errorMessage = null;
                  }),
                  child: const Text(
                    'Forgot Password?',
                    style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 20),
            ],
            AppButton(
              label: _isSignUp ? 'Create Cloud Account' : 'Log In to Account',
              isLoading: isLoading,
              onPressed: _submitAuth,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturesGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'Security & Sync Architecture',
            style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          child: const Column(
            children: [
              _FeatureTile(
                icon: Icons.shield_outlined,
                title: 'Row-Level Security (RLS)',
                subtitle: 'Your transactions are encrypted and only accessible by your account.',
              ),
              Divider(height: 20, color: border),
              _FeatureTile(
                icon: Icons.bolt_rounded,
                title: 'Delta Egress Sync',
                subtitle: 'Only changed transactions are transmitted, keeping data usage minimal.',
              ),
              Divider(height: 20, color: border),
              _FeatureTile(
                icon: Icons.offline_pin_outlined,
                title: 'Offline First Architecture',
                subtitle: 'Drift SQLite runs locally with instant speed even without internet.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildForgotPasswordForm(BuildContext context, bool isLoading) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F3EE),
              shape: BoxShape.circle,
              border: Border.all(color: border),
            ),
            child: const Icon(Icons.lock_reset_rounded, color: ink, size: 28),
          ),
          const SizedBox(height: 16),
          const Text(
            'Reset Your Password',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _waitingForResetOtp
                ? 'Enter the verification code sent to ${_emailController.text.trim()} and choose your new password.'
                : 'Enter your email address and we will send you a password reset code.',
            style: const TextStyle(fontSize: 12, color: muted, height: 1.4),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: dangerBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: dangerBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: dangerRed, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: dangerRed, fontSize: 12, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!_waitingForResetOtp) ...[
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: 'Email Address',
                labelStyle: const TextStyle(color: muted, fontSize: 13),
                prefixIcon: const Icon(Icons.email_outlined, color: muted, size: 20),
                filled: true,
                fillColor: canvas,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: border),
                ),
              ),
            ),
            const SizedBox(height: 20),
            AppButton(
              label: 'Send Reset Code',
              isLoading: isLoading,
              onPressed: _sendPasswordReset,
            ),
          ] else ...[
            Form(
              key: _resetFormKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 8,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 22,
                      letterSpacing: 4,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Code',
                      counterText: '',
                      hintStyle: const TextStyle(color: muted, letterSpacing: 4),
                      filled: true,
                      fillColor: canvas,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: border),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().length < 6) ? 'Enter code (at least 6 digits)' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _newPasswordController,
                    obscureText: _obscureNewPassword,
                    style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      labelText: 'New Password',
                      labelStyle: const TextStyle(color: muted, fontSize: 13),
                      prefixIcon: const Icon(Icons.lock_outline_rounded, color: muted, size: 20),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureNewPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: muted,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscureNewPassword = !_obscureNewPassword),
                      ),
                      filled: true,
                      fillColor: canvas,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: border),
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
                  ),
                  const SizedBox(height: 20),
                  AppButton(
                    label: 'Update Password & Sign In',
                    isLoading: isLoading,
                    onPressed: _completePasswordReset,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextButton(
            onPressed: () => setState(() {
              _isForgotPassword = false;
              _waitingForResetOtp = false;
              _errorMessage = null;
            }),
            child: const Text('Back to Sign In', style: TextStyle(color: muted, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpForm(BuildContext context, bool isLoading) {
    return Form(
      key: _otpFormKey,
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: const BoxDecoration(
                color: lime,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.mark_email_read_outlined, color: ink, size: 28),
            ),
            const SizedBox(height: 16),
            const Text(
              'Verify Your Email',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'We sent a verification code to:\n${_emailController.text.trim()}',
              style: const TextStyle(fontSize: 12, color: muted, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: dangerBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: dangerBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: dangerRed, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: dangerRed, fontSize: 12, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            TextFormField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 8,
              style: const TextStyle(
                color: ink,
                fontSize: 22,
                letterSpacing: 4,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                hintText: 'Code',
                counterText: '',
                hintStyle: const TextStyle(color: muted, letterSpacing: 4),
                filled: true,
                fillColor: canvas,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: border),
                ),
              ),
              validator: (v) => (v == null || v.trim().length < 6) ? 'Enter code (at least 6 digits)' : null,
            ),
            const SizedBox(height: 22),
            AppButton(
              label: 'Verify & Connect',
              isLoading: isLoading,
              onPressed: _verifyOtp,
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: isLoading ? null : _resendCode,
                  child: const Text('Resend Code', style: TextStyle(color: ink, fontWeight: FontWeight.w700)),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _waitingForOtp = false;
                    _errorMessage = null;
                  }),
                  child: const Text('Change Email', style: TextStyle(color: muted)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoggedInCard(
    BuildContext context,
    dynamic user,
    SyncState syncState,
  ) {
    final isSyncing = syncState.status == SyncStatus.syncing;
    final hasError = syncState.status == SyncStatus.error;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: lime,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.cloud_done_rounded, color: ink, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Connected to Cloud',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      user.email ?? 'Authenticated',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, color: border),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Status',
                style: TextStyle(color: muted, fontSize: 12),
              ),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSyncing
                          ? Colors.orange
                          : hasError
                              ? dangerRed
                              : const Color(0xFF658A47),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isSyncing
                        ? 'Syncing...'
                        : hasError
                            ? 'Error'
                            : 'Up to date',
                    style: TextStyle(
                      color: isSyncing
                          ? Colors.orange
                          : hasError
                              ? dangerRed
                              : const Color(0xFF658A47),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Last Sync',
                style: TextStyle(color: muted, fontSize: 12),
              ),
              Text(
                syncState.lastSyncedAt != null
                    ? DateFormat('MMM d, h:mm a').format(syncState.lastSyncedAt!)
                    : 'Never',
                style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          if (syncState.errorMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              syncState.errorMessage!,
              style: const TextStyle(color: dangerRed, fontSize: 11),
            ),
          ],
          const SizedBox(height: 20),
          AppButton(
            label: isSyncing ? 'Syncing...' : 'Sync Now',
            isLoading: isSyncing,
            onPressed: isSyncing ? null : () => ref.read(syncNotifierProvider.notifier).syncNow(),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: dangerRed,
              side: const BorderSide(color: Color(0xFFE8D5D1)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _confirmSignOut,
            child: const Text('Sign Out of Cloud', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncDetailsCard(
    BuildContext context,
    SyncState syncState,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Efficiency & Storage Info',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink),
          ),
          SizedBox(height: 12),
          Text(
            '• Sync runs over delta updates only to keep bandwidth and egress minimal.\n'
            '• SQLite keeps a full local copy on your iPhone for instant offline speed.\n'
            '• End-to-end Supabase Row-Level Security (RLS) protects your financial records.',
            style: TextStyle(
              color: muted,
              fontSize: 11,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F3EE),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: _CloudSyncScreenState.ink, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _CloudSyncScreenState.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _CloudSyncScreenState.muted,
                  fontSize: 10,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
