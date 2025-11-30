import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../shared/models/user.dart';

class AuthProvider extends ChangeNotifier {
  User? _user;
  bool _isLoading = false;
  String? _error;
  String? _pendingPhoneNumber;
  String? _generatedOtp;
  DateTime? _otpExpiry;
  bool _isOtpSent = false;

  // Getters
  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _user != null;
  bool get isOtpSent => _isOtpSent;
  String? get pendingPhoneNumber => _pendingPhoneNumber;
  Duration? get otpTimeRemaining {
    if (_otpExpiry == null) return null;
    final remaining = _otpExpiry!.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  // Initialize auth state listener
  void initialize() {
    _resetOtpState();
  }

  // Sign up with email and password - DEPRECATED: Use OTP authentication instead
  @Deprecated('Use OTP authentication via sendOtp and verifyOtp methods')
  Future<bool> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    _setError('Email/password signup is no longer supported. Please use OTP authentication.');
    notifyListeners();
    return false;
  }

  // Sign in with email and password - DEPRECATED: Use OTP authentication instead
  @Deprecated('Use OTP authentication via sendOtp and verifyOtp methods')
  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _setError('Email/password login is no longer supported. Please use OTP authentication.');
    notifyListeners();
    return false;
  }

  Future<String?> sendOtp({required String phoneNumber}) async {
    _setLoading(true);
    _clearError();

    final sanitizedNumber = phoneNumber.replaceAll(RegExp(r'\s+'), '');

    if (sanitizedNumber.isEmpty) {
      _setError('Please enter your phone number');
      _setLoading(false);
      return null;
    }

    if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(sanitizedNumber)) {
      _setError('Please enter a valid phone number');
      _setLoading(false);
      return null;
    }

    await Future.delayed(const Duration(milliseconds: 300));

    final random = Random();
    final otp = (random.nextInt(900000) + 100000).toString();

    _pendingPhoneNumber = sanitizedNumber;
    _generatedOtp = otp;
    _otpExpiry = DateTime.now().add(const Duration(minutes: 5));
    _isOtpSent = true;

    _setLoading(false);

    return otp;
  }

  Future<bool> verifyOtp({required String otp}) async {
    _setLoading(true);
    _clearError();

    await Future.delayed(const Duration(milliseconds: 300));

    if (!_isOtpSent || _generatedOtp == null || _pendingPhoneNumber == null) {
      _setError('Please request an OTP first');
      _setLoading(false);
      return false;
    }

    if (_otpExpiry != null && DateTime.now().isAfter(_otpExpiry!)) {
      _setError('The OTP has expired. Please request a new one.');
      _resetOtpState();
      _setLoading(false);
      return false;
    }

    if (otp.trim() != _generatedOtp) {
      _setError('Invalid OTP. Please try again.');
      _setLoading(false);
      return false;
    }

    final normalizedNumber = _pendingPhoneNumber!.replaceAll(RegExp(r'[^0-9+]'), '');
    final maskedNumber = normalizedNumber.length >= 4
        ? 'User ${normalizedNumber.substring(normalizedNumber.length - 4)}'
        : 'Fitness User';

    _user = User(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: maskedNumber,
      email: '$normalizedNumber@otp.login',
      profileImageUrl: null,
      dateOfBirth: DateTime(2000, 1, 1),
      gender: 'unspecified',
      height: 170,
      weight: 70,
      fitnessLevel: 'beginner',
      goals: const ['Stay fit'],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    _resetOtpState();
    _setLoading(false);
    return true;
  }

  // Sign out
  Future<void> signOut() async {
    _setLoading(true);
    _user = null;
    _resetOtpState();
    _setLoading(false);
  }

  // Reset password
  Future<bool> resetPassword(String email) async {
    _setLoading(true);
    _clearError();

    // No-op for in-memory auth
    await Future.delayed(const Duration(milliseconds: 300));
    _setLoading(false);
    return true;
  }

  // Update user profile
  Future<bool> updateProfile({
    String? displayName,
    String? photoURL,
  }) async {
    _setLoading(true);
    _clearError();

    if (_user == null) {
      _setLoading(false);
      return false;
    }
    _user = _user!.copyWith(
      name: displayName ?? _user!.name,
      profileImageUrl: photoURL ?? _user!.profileImageUrl,
      updatedAt: DateTime.now(),
    );
    _setLoading(false);
    notifyListeners();
    return true;
  }

  // Helper methods
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }

  void clearError() {
    _clearError();
  }

  void _resetOtpState() {
    _pendingPhoneNumber = null;
    _generatedOtp = null;
    _otpExpiry = null;
    _isOtpSent = false;
  }
}

