import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'package:eco_echo/domain/services/focus_service.dart';

/// Data Layer — Do-Not-Disturb service implementation.
///
/// Drives Android's notification interruption filter over a `MethodChannel`
/// (`eco_echo/dnd`, handled in `MainActivity.kt`) — a tiny self-written native
/// bridge instead of a third-party plugin. All platform-channel knowledge is
/// confined here, behind the [FocusService] contract.
///
/// Everything is guarded so the rest of the app can call it unconditionally:
/// on iOS/desktop (no DND API) or before the user has granted "Do Not Disturb
/// access", the methods quietly do nothing rather than throwing.
class DndFocusService implements FocusService {
  static const MethodChannel _channel = MethodChannel('eco_echo/dnd');

  bool get _isAndroid {
    try {
      return Platform.isAndroid;
    } catch (_) {
      // Platform is unavailable in some test environments — treat as unsupported.
      return false;
    }
  }

  @override
  Future<bool> get isSupported async => _isAndroid;

  @override
  Future<bool> get isAvailable async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isAccessGranted') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> requestAccess() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('requestAccess');
    } catch (_) {
      // Settings screen unavailable — nothing more we can do.
    }
  }

  @override
  Future<void> silenceNotifications() async {
    if (!_isAndroid) return;
    try {
      // The native side no-ops if access isn't granted, so we can call freely.
      await _channel.invokeMethod<void>('silence');
    } catch (_) {
      // Filter change failed (e.g. access revoked) — leave notifications as-is.
    }
  }

  @override
  Future<void> restoreNotifications() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('restore');
    } catch (_) {
      // Nothing we can do; the user can clear DND from the system shade.
    }
  }
}
