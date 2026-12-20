import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Single fail-closed owner for Android FLAG_SECURE screen capture protection.
///
/// Ordinary public foreground screens may allow capture once the foreground is
/// confirmed safe. Any sensitive scope, active authorization grant, lock
/// screen, or background/inactive lifecycle state immediately forces
/// `FLAG_SECURE` ON and only clears it post-frame after all sensitive scopes
/// and transitions have completed.
class CaptureProtectionService {
  CaptureProtectionService({
    Future<bool> Function(bool secure)? setNativeSecure,
    Future<bool> Function(bool secure, int epoch)? setNativeSecureWithEpoch,
  }) : _setNativeSecure =
           setNativeSecureWithEpoch ??
           (setNativeSecure != null
               ? (secure, _) => setNativeSecure(secure)
               : _defaultPlatformCall) {
    if (setNativeSecure == null && setNativeSecureWithEpoch == null) {
      _channel.setMethodCallHandler(_handleNativeCall);
    }
  }

  static const MethodChannel _channel = MethodChannel('noteable/privacy_capture');

  final Future<bool> Function(bool secure, int epoch) _setNativeSecure;
  final Set<String> _scopes = <String>{};

  bool _authorizationProtected = false;
  bool _lifecycleProtected = false;
  bool _nativeSecure = true;
  bool _clearScheduled = false;
  int _epoch = 0;

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onWindowFocusGained') {
      // Native re-enabled FLAG_SECURE on focus loss; converge state once focused.
      _nativeSecure = true;
      if (isProtected) {
        unawaited(_enforceSecureNow());
      } else {
        _scheduleSyncAfterFrame();
      }
    }
  }

  bool get isProtected =>
      _scopes.isNotEmpty || _authorizationProtected || _lifecycleProtected;

  @visibleForTesting
  bool get nativeSecure => _nativeSecure;

  @visibleForTesting
  Set<String> get activeScopes => Set.unmodifiable(_scopes);

  static Future<bool> _defaultPlatformCall(bool secure, int epoch) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'setCaptureProtection',
        <String, Object>{'secure': secure, 'epoch': epoch},
      );
      return result ?? true;
    } on MissingPluginException {
      // Host unit/widget tests do not register Android platform channels.
      return secure;
    } catch (_) {
      // Fail-closed on any unexpected native error.
      return true;
    }
  }

  /// Acquires [scope] and awaits native FLAG_SECURE enforcement before sensitive
  /// pixels are rendered.
  Future<void> acquireScope(String scope) async {
    _scopes.add(scope);
    await _enforceSecureNow();
  }

  /// Releases [scope] and clears FLAG_SECURE post-frame only if no other
  /// sensitive scope, authorization grant, or lifecycle shield remains active.
  void releaseScope(String scope) {
    _scopes.remove(scope);
    _scheduleSyncAfterFrame();
  }

  /// Updates authorization and lifecycle protection state from PrivacyHost.
  void syncHostState({
    required bool authorizationProtected,
    required bool lifecycleProtected,
  }) {
    _authorizationProtected = authorizationProtected;
    _lifecycleProtected = lifecycleProtected;
    if (isProtected) {
      unawaited(_enforceSecureNow());
    } else {
      _scheduleSyncAfterFrame();
    }
  }

  Future<void> _enforceSecureNow() async {
    final callEpoch = ++_epoch;
    _nativeSecure = true;
    final ack = await _setNativeSecure(true, callEpoch);
    if (callEpoch == _epoch) {
      _nativeSecure = ack || isProtected;
    }
  }

  void _scheduleSyncAfterFrame() {
    if (_clearScheduled || isProtected) return;
    _clearScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _clearScheduled = false;
      if (isProtected) {
        unawaited(_enforceSecureNow());
      } else {
        unawaited(_clearSecureIfSafe());
      }
    });
  }

  Future<void> _clearSecureIfSafe() async {
    if (isProtected) {
      await _enforceSecureNow();
      return;
    }
    final callEpoch = ++_epoch;
    final ack = await _setNativeSecure(false, callEpoch);
    if (callEpoch == _epoch && !isProtected) {
      _nativeSecure = ack;
    } else if (isProtected) {
      await _enforceSecureNow();
    }
  }
}
