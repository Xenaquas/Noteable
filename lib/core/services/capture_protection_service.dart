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
    Future<bool> Function(bool secure, int epoch, int generation)?
    setNativeSecureWithGeneration,
  }) {
    if (setNativeSecureWithGeneration != null) {
      _setNativeSecure = setNativeSecureWithGeneration;
    } else if (setNativeSecureWithEpoch != null) {
      _setNativeSecure = (secure, epoch, _) =>
          setNativeSecureWithEpoch(secure, epoch);
    } else if (setNativeSecure != null) {
      _setNativeSecure = (secure, _, __) => setNativeSecure(secure);
    } else {
      _setNativeSecure = _defaultPlatformCall;
      _channel.setMethodCallHandler(_handleNativeCall);
    }
  }

  static const MethodChannel _channel = MethodChannel('notehaven/privacy_capture');

  late final Future<bool> Function(bool secure, int epoch, int generation)
  _setNativeSecure;
  final Set<String> _scopes = <String>{};

  bool _authorizationProtected = false;
  bool _lifecycleProtected = false;
  bool _nativeSecure = true;
  bool _clearScheduled = false;
  int _epoch = 0;
  int _nativeGeneration = 0;

  @visibleForTesting
  Future<void> handleNativeCallForTest(MethodCall call) =>
      _handleNativeCall(call);

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onWindowFocusGained') {
      final args = call.arguments;
      if (args is Map) {
        final rawGeneration = args['generation'];
        if (rawGeneration is int && rawGeneration > _nativeGeneration) {
          _nativeGeneration = rawGeneration;
        }
      }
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
  int get nativeGeneration => _nativeGeneration;

  @visibleForTesting
  Set<String> get activeScopes => Set.unmodifiable(_scopes);

  static Future<bool> _defaultPlatformCall(
    bool secure,
    int epoch,
    int generation,
  ) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'setCaptureProtection',
        <String, Object>{
          'secure': secure,
          'epoch': epoch,
          'generation': generation,
        },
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
    final ack = await _setNativeSecure(true, callEpoch, _nativeGeneration);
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
    final ack = await _setNativeSecure(false, callEpoch, _nativeGeneration);
    if (callEpoch == _epoch && !isProtected) {
      _nativeSecure = ack;
    } else if (callEpoch == _epoch && isProtected) {
      await _enforceSecureNow();
    }
  }
}
