import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart' as provider;

import '../../../../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  String? _debugOtp;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: provider.Consumer<AuthProvider>(
            builder: (context, authProvider, _) {
              return Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),

                    // Logo and Title
                    const Icon(
                      Icons.fitness_center,
                      size: 80,
                      color: AppTheme.primaryColor,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Welcome Back!',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in using a one-time passcode',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: Colors.grey[600],
                          ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 48),

                    // Phone Number Field
                    TextFormField(
                      controller: _phoneController,
                      enabled: !authProvider.isOtpSent,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: Icon(Icons.phone_outlined),
                        hintText: '+11234567890',
                      ),
                      validator: (value) {
                        if (!authProvider.isOtpSent) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your phone number';
                          }
                          final sanitized = value.replaceAll(RegExp(r'\s+'), '');
                          if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(sanitized)) {
                            return 'Please enter a valid phone number';
                          }
                        }
                        return null;
                      },
                      onChanged: (_) => _clearAuthError(),
                    ),

                    const SizedBox(height: 16),

                    // OTP Field
                    if (authProvider.isOtpSent)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Enter OTP',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                            validator: (value) {
                              if (authProvider.isOtpSent) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please enter the OTP';
                                }
                                if (value.trim().length != 6) {
                                  return 'OTP must be 6 digits';
                                }
                              }
                              return null;
                      },
                            onChanged: (_) => _clearAuthError(),
                          ),
                          if (_debugOtp != null && kDebugMode) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Demo OTP: $_debugOtp',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.grey[600],
                                    fontStyle: FontStyle.italic,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),

                    if (authProvider.isOtpSent)
                      const SizedBox(height: 24)
                    else
                      const SizedBox(height: 32),

                    // Primary Action Button
                    ElevatedButton(
                      onPressed: authProvider.isLoading
                          ? null
                          : () {
                              if (authProvider.isOtpSent) {
                                _handleVerifyOtp();
                              } else {
                                _handleSendOtp();
                              }
                            },
                      child: authProvider.isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              authProvider.isOtpSent ? 'Verify & Continue' : 'Send OTP',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),

                    const SizedBox(height: 12),

                    // Resend OTP
                    if (authProvider.isOtpSent)
                      TextButton(
                        onPressed: authProvider.isLoading ? null : _handleSendOtp,
                        child: const Text('Resend OTP'),
                      ),

                    const SizedBox(height: 16),

                    // Error Message
                    if (authProvider.error != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red[200]!),
                        ),
                        child: Text(
                          authProvider.error!,
                          style: TextStyle(color: Colors.red[700]),
                          textAlign: TextAlign.center,
                        ),
                      ),

                    const SizedBox(height: 24),

                    // Sign Up Link
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "New here? ",
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                        TextButton(
                          onPressed: () => context.go('/signup'),
                          child: const Text(
                            'Create Account',
                            style: TextStyle(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const Spacer(),

                    // Back to Onboarding
                    TextButton(
                      onPressed: () => context.go('/onboarding'),
                      child: Text(
                        'Back to Onboarding',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _clearAuthError() {
    final authProvider = provider.Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.error != null) {
      authProvider.clearError();
    }
  }

  Future<void> _handleSendOtp() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      _showSnackBar('Please enter your phone number');
      return;
    }

    final authProvider = provider.Provider.of<AuthProvider>(context, listen: false);

    if (!authProvider.isOtpSent) {
      if (!_formKey.currentState!.validate()) {
        return;
      }
    }

    FocusScope.of(context).unfocus();

    final otp = await authProvider.sendOtp(phoneNumber: phone);
    if (!mounted) return;

    if (otp != null) {
      setState(() {
        _debugOtp = otp;
      });

      if (kDebugMode) {
        _showSnackBar('OTP sent (demo): $otp');
      } else {
        _showSnackBar('OTP sent successfully');
      }
    }
  }

  Future<void> _handleVerifyOtp() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();
    final authProvider = provider.Provider.of<AuthProvider>(context, listen: false);

    final success = await authProvider.verifyOtp(
      otp: _otpController.text.trim(),
    );

    if (success && mounted) {
      _otpController.clear();
      context.go('/home');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

   