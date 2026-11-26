import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../components/app_button.dart';
import '../../providers/auth_provider.dart';
import '../../providers/sync_provider.dart';
import '../../../core/services/sync_service.dart';

class CloudSyncScreen extends ConsumerStatefulWidget {
  const CloudSyncScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const CloudSyncScreen());

  @override
  ConsumerState<CloudSyncScreen> createState() => _CloudSyncScreenState();
}

class _CloudSyncScreenState extends ConsumerState<CloudSyncScreen> {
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
            backgroundColor: context.appColors.error,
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
            backgroundColor: context.appColors.error,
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
          SnackBar(content: Text(msg), backgroundColor: context.appColors.error),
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
          SnackBar(content: Text(msg), backgroundColor: context.appColors.error),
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
          SnackBar(content: Text(msg), backgroundColor: context.appColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final user = ref.watch(currentUserProvider);
    final syncState = ref.watch(syncNotifierProvider);
    final authState = ref.watch(authControllerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: colors.background,
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.0, -0.7),
            radius: 1.2,
            colors: isDark
                ? [const Color(0xFF1E3A8A).withValues(alpha: 0.3), colors.background]
                : [colors.primaryAction.withValues(alpha: 0.1), colors.background],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildAppBar(context, colors),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    if (user != null) ...[
                      _buildLoggedInCard(context, colors, user, syncState),
                      const SizedBox(height: 24),
                      _buildSyncDetailsCard(context, colors, syncState),
                    ] else if (_waitingForOtp) ...[
                      _buildOtpForm(context, colors, authState.isLoading),
                    ] else if (_isForgotPassword) ...[
                      _buildForgotPasswordForm(context, colors, authState.isLoading),
                    ] else ...[
                      _buildLoggedOutHero(context, colors),
                      const SizedBox(height: 24),
                      _buildAuthForm(context, colors, authState.isLoading),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, AppColorsExtension colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: colors.textPrimary, size: 20),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Text(
            'Cloud Sync & Backup',
            style: AppTypography.title.copyWith(fontSize: 20, color: colors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildLoggedOutHero(BuildContext context, AppColorsExtension colors) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primaryAction.withValues(alpha: 0.15),
            ),
            child: Icon(Icons.cloud_upload_outlined, color: colors.primaryAction, size: 40),
          ),
          const SizedBox(height: 16),
          Text(
            'Sync With Supabase Cloud',
            style: AppTypography.title.copyWith(fontSize: 18, color: colors.textPrimary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Keep your budget and transactions automatically backed up and synchronized across all your devices.',
            style: AppTypography.body.copyWith(fontSize: 14, color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildAuthForm(BuildContext context, AppColorsExtension colors, bool isLoading) {
    return Form(
      key: _formKey,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _isSignUp = false;
                      _errorMessage = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: !_isSignUp ? colors.primaryAction : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Sign In',
                        style: AppTypography.label.copyWith(
                          color: !_isSignUp ? Colors.white : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _isSignUp = true;
                      _errorMessage = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _isSignUp ? colors.primaryAction : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Register',
                        style: AppTypography.label.copyWith(
                          color: _isSignUp ? Colors.white : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: colors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: colors.error, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: colors.error, fontSize: 13, height: 1.3),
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
              style: TextStyle(color: colors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Email (e.g. Gmail)',
                labelStyle: TextStyle(color: colors.textSecondary),
                prefixIcon: Icon(Icons.email_outlined, color: colors.textSecondary),
                filled: true,
                fillColor: colors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              style: TextStyle(color: colors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Password',
                labelStyle: TextStyle(color: colors.textSecondary),
                prefixIcon: Icon(Icons.lock_outline, color: colors.textSecondary),
                filled: true,
                fillColor: colors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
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
                  child: Text(
                    'Forgot Password?',
                    style: TextStyle(color: colors.primaryAction, fontSize: 13),
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 24),
            ],
            AppButton(
              label: _isSignUp ? 'Create Cloud Account' : 'Sign In & Sync',
              isLoading: isLoading,
              onPressed: _submitAuth,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForgotPasswordForm(BuildContext context, AppColorsExtension colors, bool isLoading) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primaryAction.withValues(alpha: 0.15),
            ),
            child: Icon(Icons.lock_reset_rounded, color: colors.primaryAction, size: 36),
          ),
          const SizedBox(height: 16),
          Text(
            'Reset Your Password',
            style: AppTypography.title.copyWith(fontSize: 18, color: colors.textPrimary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _waitingForResetOtp
                ? 'Enter the 6-digit code sent to ${_emailController.text.trim()} and choose your new password.'
                : 'Enter your email address and we will send you a reset code.',
            style: AppTypography.body.copyWith(fontSize: 14, color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: colors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.error.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: colors.error, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: colors.error, fontSize: 13, height: 1.3),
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
              style: TextStyle(color: colors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Email Address',
                labelStyle: TextStyle(color: colors.textSecondary),
                prefixIcon: Icon(Icons.email_outlined, color: colors.textSecondary),
                filled: true,
                fillColor: colors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 24),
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
                    maxLength: 6,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 22,
                      letterSpacing: 6,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      hintText: '123456',
                      counterText: '',
                      hintStyle: TextStyle(color: colors.textDisabled, letterSpacing: 6),
                      filled: true,
                      fillColor: colors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().length < 6) ? 'Enter 6-digit code' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _newPasswordController,
                    obscureText: true,
                    style: TextStyle(color: colors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'New Password',
                      labelStyle: TextStyle(color: colors.textSecondary),
                      prefixIcon: Icon(Icons.lock_outline, color: colors.textSecondary),
                      filled: true,
                      fillColor: colors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
                  ),
                  const SizedBox(height: 24),
                  AppButton(
                    label: 'Update Password & Sign In',
                    isLoading: isLoading,
                    onPressed: _completePasswordReset,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => setState(() {
              _isForgotPassword = false;
              _waitingForResetOtp = false;
              _errorMessage = null;
            }),
            child: Text('Back to Sign In', style: TextStyle(color: colors.textSecondary)),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpForm(BuildContext context, AppColorsExtension colors, bool isLoading) {
    return Form(
      key: _otpFormKey,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primaryAction.withValues(alpha: 0.15),
              ),
              child: Icon(Icons.mark_email_read_outlined, color: colors.primaryAction, size: 36),
            ),
            const SizedBox(height: 16),
            Text(
              'Verify Your Email',
              style: AppTypography.title.copyWith(fontSize: 18, color: colors.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'We sent a 6-digit confirmation code to:\n${_emailController.text.trim()}',
              style: AppTypography.body.copyWith(fontSize: 14, color: colors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: colors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: colors.error, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: colors.error, fontSize: 13, height: 1.3),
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
              maxLength: 6,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 24,
                letterSpacing: 8,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                hintText: '123456',
                counterText: '',
                hintStyle: TextStyle(color: colors.textDisabled, letterSpacing: 8),
                filled: true,
                fillColor: colors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              validator: (v) => (v == null || v.trim().length < 6) ? 'Enter 6-digit code' : null,
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'Verify & Connect',
              isLoading: isLoading,
              onPressed: _verifyOtp,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: isLoading ? null : _resendCode,
                  child: Text('Resend Code', style: TextStyle(color: colors.primaryAction)),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _waitingForOtp = false;
                    _errorMessage = null;
                  }),
                  child: Text('Change Email', style: TextStyle(color: colors.textSecondary)),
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
    AppColorsExtension colors,
    dynamic user,
    SyncState syncState,
  ) {
    final isSyncing = syncState.status == SyncStatus.syncing;
    final hasError = syncState.status == SyncStatus.error;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.income.withValues(alpha: 0.15),
                ),
                child: Icon(Icons.cloud_done_rounded, color: colors.income, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Connected to Cloud',
                      style: AppTypography.title.copyWith(fontSize: 16, color: colors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email ?? 'Authenticated',
                      style: AppTypography.caption.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Status',
                style: AppTypography.caption.copyWith(color: colors.textSecondary),
              ),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSyncing
                          ? colors.warning
                          : hasError
                              ? colors.error
                              : colors.income,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isSyncing
                        ? 'Syncing...'
                        : hasError
                            ? 'Error'
                            : 'Up to date',
                    style: AppTypography.label.copyWith(
                      color: isSyncing
                          ? colors.warning
                          : hasError
                              ? colors.error
                              : colors.income,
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
              Text(
                'Last Sync',
                style: AppTypography.caption.copyWith(color: colors.textSecondary),
              ),
              Text(
                syncState.lastSyncedAt != null
                    ? DateFormat('MMM d, h:mm a').format(syncState.lastSyncedAt!)
                    : 'Never',
                style: AppTypography.caption.copyWith(color: colors.textPrimary),
              ),
            ],
          ),
          if (syncState.errorMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              syncState.errorMessage!,
              style: AppTypography.caption.copyWith(color: colors.error),
            ),
          ],
          const SizedBox(height: 20),
          AppButton(
            label: isSyncing ? 'Syncing...' : 'Sync Now',
            isLoading: isSyncing,
            onPressed: isSyncing ? null : () => ref.read(syncNotifierProvider.notifier).syncNow(),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncDetailsCard(
    BuildContext context,
    AppColorsExtension colors,
    SyncState syncState,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Efficiency & Storage Info',
            style: AppTypography.title.copyWith(fontSize: 16, color: colors.textPrimary),
          ),
          const SizedBox(height: 12),
          Text(
            '• Sync runs over delta updates only to keep egress minimal.\n'
            '• SQLite keeps full local copy on iPhone for instant offline speed.\n'
            '• End-to-end Row-Level Security (RLS) protects your financial records.',
            style: AppTypography.caption.copyWith(
              color: colors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
              side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: colors.surfaceElevated,
                  title: const Text('Sign Out?'),
                  content: const Text(
                    'Your local data will remain safe on your iPhone. Cloud syncing will pause until you sign in again.',
                  ),
                  actions: [
                    TextButton(
                      child: const Text('Cancel'),
                      onPressed: () => Navigator.of(ctx).pop(false),
                    ),
                    TextButton(
                      child: Text('Sign Out', style: TextStyle(color: colors.error)),
                      onPressed: () => Navigator.of(ctx).pop(true),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                await ref.read(authControllerProvider.notifier).signOut();
              }
            },
            child: const Text('Sign Out of Cloud'),
          ),
        ],
      ),
    );
  }
}
