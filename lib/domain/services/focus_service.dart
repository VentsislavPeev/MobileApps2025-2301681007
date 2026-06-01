/// Domain Layer — Do-Not-Disturb service contract.
///
/// Abstracts *how* the device silences notifications while Deep Focus is on.
/// The ViewModel depends only on this, so the platform DND backend
/// (`flutter_dnd` / Android `NotificationManager` today) is isolated and
/// mockable — exactly like [AudioService] isolates the audio backend.
///
/// Silencing notifications is best-effort and Android-only: it needs the
/// user-granted "Do Not Disturb access" permission, and there is no equivalent
/// API on iOS. Implementations therefore never throw on an unsupported
/// platform or a missing grant — they simply do nothing.
abstract class FocusService {
  /// Whether this platform exposes a DND/notification-silencing API at all,
  /// regardless of whether the user has granted access. `false` on iOS and
  /// desktop. Lets the UI decide whether to even mention notification silencing.
  Future<bool> get isSupported;

  /// Whether this device can silence notifications *and* the user has granted
  /// the permission to do so. `false` on iOS, desktop, or when access is not
  /// yet granted.
  Future<bool> get isAvailable;

  /// Opens the system screen where the user grants "Do Not Disturb access".
  /// No-op where unsupported.
  Future<void> requestAccess();

  /// Silences notifications (enters Do Not Disturb). No-op if unavailable.
  Future<void> silenceNotifications();

  /// Restores normal notification behaviour (leaves Do Not Disturb). No-op if
  /// unavailable.
  Future<void> restoreNotifications();
}
