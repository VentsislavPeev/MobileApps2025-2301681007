import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'package:eco_echo/data/models/sound_mix_model.dart';
import 'package:eco_echo/data/models/sound_model.dart';
import 'package:eco_echo/domain/presets/mix_presets.dart';
import 'package:eco_echo/domain/repositories/mix_repository.dart';
import 'package:eco_echo/domain/repositories/sound_repository.dart';
import 'package:eco_echo/domain/services/audio_service.dart';
import 'package:eco_echo/domain/services/focus_service.dart';

/// Presentation Layer — ViewModel for the Dashboard screen.
///
/// Responsibilities:
///   1. Load the sound catalog, saved mixes, and resolve the built-in presets.
///   2. Play / stop mixes (saved ones or presets) through the [AudioService].
///   3. Own Deep Focus Mode: sensor-driven (face down), which starts the chosen
///      "focus soundscape" and silences notifications via the [FocusService].
class DashboardViewModel extends ChangeNotifier {
  final MixRepository _mixRepository;
  final SoundRepository _soundRepository;
  final AudioService _audio;
  final FocusService _focus;

  StreamSubscription<AccelerometerEvent>? _accelSubscription;

  /// When the device lies flat and face down, the Z axis reads roughly
  /// -9.8 m/s². Past this threshold counts as "face down" and enables Deep
  /// Focus; any other orientation disables it.
  static const double _faceDownThreshold = -8.0;

  DashboardViewModel(
    this._mixRepository,
    this._soundRepository,
    this._audio,
    this._focus,
  ) {
    load();
    _subscribeToSensors();
  }

  // ---- Catalog + mix list state ------------------------------------------

  List<Sound> _sounds = const [];
  List<SoundMix> _mixes = const [];
  List<SoundMix> _presets = const [];
  bool _isLoading = false;

  List<Sound> get sounds => _sounds;
  List<SoundMix> get mixes => _mixes;
  List<SoundMix> get presets => _presets;
  bool get isLoading => _isLoading;
  bool get isEmpty => !_isLoading && _mixes.isEmpty;

  /// Sounds indexed by id, for resolving a mix's levels into playable tracks.
  Map<int, Sound> get _soundsById => {
        for (final s in _sounds)
          if (s.id != null) s.id!: s,
      };

  // ---- Playback state ----------------------------------------------------

  SoundMix? _nowPlaying;

  SoundMix? get nowPlaying => _nowPlaying;
  bool get hasPlayback => _nowPlaying != null;

  /// Whether [mix] is the one currently playing. Matches presets by identity
  /// (they are shared instances) and saved mixes by their database id.
  bool isPlaying(SoundMix mix) {
    final current = _nowPlaying;
    if (current == null) return false;
    if (identical(current, mix)) return true;
    return mix.id != null && current.id == mix.id;
  }

  // ---- Deep Focus state --------------------------------------------------

  bool _isDeepFocusMode = false;
  SoundMix? _focusMix; // soundscape to auto-play in Deep Focus

  bool get isDeepFocusMode => _isDeepFocusMode;
  SoundMix? get focusMix => _focusMix;

  /// Saved mixes plus presets — the candidates for the focus soundscape picker.
  List<SoundMix> get focusChoices => [..._presets, ..._mixes];

  // ---- Loading -----------------------------------------------------------

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();

    _sounds = await _soundRepository.getAllSounds();
    _mixes = await _mixRepository.getAllMixes();
    _presets = MixPresets.resolve(_sounds);
    _focusMix ??= _presets.isNotEmpty ? _presets.first : null;

    _isLoading = false;
    notifyListeners();
  }

  /// Reloads just the saved mixes (after returning from the Mixer).
  Future<void> loadMixes() async {
    _mixes = await _mixRepository.getAllMixes();
    notifyListeners();
  }

  Future<void> deleteMix(int id) async {
    if (_nowPlaying?.id == id) {
      await stopPlayback();
    }
    await _mixRepository.deleteMix(id);
    _mixes = _mixes.where((m) => m.id != id).toList();
    if (_focusMix?.id == id) {
      final choices = focusChoices;
      _focusMix = choices.isEmpty ? null : choices.first;
    }
    notifyListeners();
  }

  // ---- Playback ----------------------------------------------------------

  /// Builds the id -> (asset, volume) track map for [mix], skipping any sound
  /// whose catalog entry is gone and any zero-volume level.
  Map<int, AudioTrack> _tracksFor(SoundMix mix) {
    final byId = _soundsById;
    final tracks = <int, AudioTrack>{};
    mix.levels.forEach((soundId, volume) {
      final sound = byId[soundId];
      if (sound != null && volume > 0) {
        tracks[soundId] = AudioTrack(
          assetPath: sound.assetPath,
          volume: volume,
          isLocalFile: sound.isLocalFile,
        );
      }
    });
    return tracks;
  }

  /// Plays [mix], or stops if it is already the one playing.
  Future<void> togglePlayback(SoundMix mix) async {
    if (isPlaying(mix)) {
      await stopPlayback();
    } else {
      await _audio.playTracks(_tracksFor(mix));
      _nowPlaying = mix;
      notifyListeners();
    }
  }

  Future<void> stopPlayback() async {
    await _audio.stop();
    _nowPlaying = null;
    notifyListeners();
  }

  // ---- Deep Focus --------------------------------------------------------

  void setFocusMix(SoundMix? mix) {
    _focusMix = mix;
    notifyListeners();
  }

  Future<void> _setDeepFocus(bool value) async {
    if (_isDeepFocusMode == value) return;
    _isDeepFocusMode = value;

    if (value) {
      // Silence notifications first so they're already muted as focus begins.
      await _focus.silenceNotifications();
      final mix = _focusMix;
      if (mix != null) {
        await _audio.playTracks(_tracksFor(mix));
        _nowPlaying = mix;
      }
    } else {
      await _focus.restoreNotifications();
      await stopPlayback();
    }
    notifyListeners();
  }

  /// Whether this platform can silence notifications at all (Android yes, iOS/
  /// desktop no). The UI uses this to decide whether to mention the feature.
  Future<bool> get supportsNotificationSilencing => _focus.isSupported;

  /// Whether notifications will actually be silenced in Deep Focus: supported
  /// *and* the user has granted "Do Not Disturb access". The UI offers the
  /// access prompt when this is false; Deep Focus still works (audio only).
  Future<bool> get canSilenceNotifications => _focus.isAvailable;

  /// Sends the user to the system "Do Not Disturb access" settings screen.
  Future<void> requestNotificationAccess() => _focus.requestAccess();

  // ---- Sensor handling ---------------------------------------------------

  void _subscribeToSensors() {
    // `normalInterval` (~200ms) is plenty for detecting orientation changes.
    _accelSubscription = accelerometerEventStream(
      samplingPeriod: SensorInterval.normalInterval,
    ).listen(
      _onAccelerometerEvent,
      onError: (_) {
        // Some emulators/desktops have no accelerometer — fail silently; Deep
        // Focus simply stays off there.
      },
      cancelOnError: false,
    );
  }

  void _onAccelerometerEvent(AccelerometerEvent event) {
    // Deep Focus follows the phone's orientation live: face down enables it,
    // any other position disables it. `_setDeepFocus` is a no-op when the
    // state is unchanged, so this only acts on actual flips.
    _setDeepFocus(event.z < _faceDownThreshold);
  }

  @override
  void dispose() {
    _accelSubscription?.cancel();
    // Don't leave the device stuck in Do Not Disturb if we're torn down mid-focus.
    if (_isDeepFocusMode) unawaited(_focus.restoreNotifications());
    super.dispose();
  }
}
