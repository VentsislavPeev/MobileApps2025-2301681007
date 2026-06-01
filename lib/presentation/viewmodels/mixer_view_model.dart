import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:eco_echo/data/models/sound_mix_model.dart';
import 'package:eco_echo/data/models/sound_model.dart';
import 'package:eco_echo/domain/repositories/mix_repository.dart';
import 'package:eco_echo/domain/repositories/sound_repository.dart';
import 'package:eco_echo/domain/services/audio_service.dart';

/// Presentation Layer — ViewModel for the Mixer screen.
///
/// The user builds a soundscape by picking sounds from the catalog and setting
/// each one's volume (0.0 – 1.0). A sound is "in" the mix once it has been
/// selected; an unselected sound is absent entirely. One sound on its own is a
/// valid mix. Drives a live preview and persists through the [MixRepository].
/// Also exposes catalog management (add/delete sounds) via the
/// [SoundRepository].
class MixerViewModel extends ChangeNotifier {
  final MixRepository _mixRepository;
  final SoundRepository _soundRepository;
  final AudioService _audio;

  MixerViewModel(this._mixRepository, this._soundRepository, this._audio,
      {required List<Sound> catalog})
      : _catalog = List.unmodifiable(catalog);

  // ---- State -------------------------------------------------------------

  List<Sound> _catalog;
  int? _editingId; // non-null when editing an existing mix
  String _name = '';
  // soundId -> volume for the sounds currently included in the mix.
  final Map<int, double> _levels = {};
  bool _isSaving = false;
  bool _isPreviewing = false;

  List<Sound> get catalog => _catalog;
  String get name => _name;
  bool get isSaving => _isSaving;
  bool get isPreviewing => _isPreviewing;
  bool get isEditing => _editingId != null;

  /// Whether [sound] is part of the mix.
  bool isSelected(Sound sound) =>
      sound.id != null && _levels.containsKey(sound.id);

  /// Volume for [sound] (0.0 if not selected).
  double volumeOf(Sound sound) =>
      sound.id == null ? 0.0 : (_levels[sound.id] ?? 0.0);

  /// Need at least a name and one selected sound to save.
  bool get canSave =>
      _name.trim().isNotEmpty && _levels.isNotEmpty && !_isSaving;

  // ---- Mutations (called by the UI) --------------------------------------

  void setName(String value) {
    _name = value;
    notifyListeners();
  }

  /// Adds [sound] to the mix (default volume 0.5) or removes it.
  void toggleSound(Sound sound) {
    final id = sound.id;
    if (id == null) return;
    if (_levels.containsKey(id)) {
      _levels.remove(id);
    } else {
      _levels[id] = 0.5;
    }
    _applyPreview();
    notifyListeners();
  }

  /// Sets the volume of an already-selected sound.
  void setVolume(Sound sound, double value) {
    final id = sound.id;
    if (id == null || !_levels.containsKey(id)) return;
    _levels[id] = value;
    _applyPreview();
    notifyListeners();
  }

  /// Loads an existing mix (or a preset) into the editor.
  void loadMix(SoundMix mix) {
    _editingId = mix.id;
    _name = mix.name;
    _levels
      ..clear()
      ..addAll(mix.levels);
    notifyListeners();
  }

  // ---- Audio preview -----------------------------------------------------

  Map<int, AudioTrack> _tracks() {
    final byId = {
      for (final s in _catalog)
        if (s.id != null) s.id!: s,
    };
    final tracks = <int, AudioTrack>{};
    _levels.forEach((soundId, volume) {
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

  /// Starts/stops hearing the current configuration live.
  Future<void> togglePreview() async {
    if (_isPreviewing) {
      await _audio.stop();
      _isPreviewing = false;
    } else {
      await _audio.playTracks(_tracks());
      _isPreviewing = true;
    }
    notifyListeners();
  }

  /// Re-syncs the engine with the current selection while previewing. Replays
  /// the full track set so newly added/removed sounds take effect immediately.
  void _applyPreview() {
    if (_isPreviewing) {
      unawaited(_audio.playTracks(_tracks()));
    }
  }

  SoundMix _draft() => SoundMix(
        id: _editingId,
        name: _name.trim(),
        levels: Map<int, double>.from(_levels),
      );

  // ---- Catalog management ------------------------------------------------

  /// Adds a user sound to the catalog and refreshes the local list.
  Future<void> addSound(Sound sound) async {
    final id = await _soundRepository.addSound(sound);
    _catalog = List.unmodifiable([..._catalog, sound.copyWith(id: id)]);
    notifyListeners();
  }

  /// Deletes a (non-built-in) sound, also removing it from the working mix.
  Future<void> deleteSound(Sound sound) async {
    final id = sound.id;
    if (id == null || sound.isBuiltIn) return;
    await _soundRepository.deleteSound(id);
    _catalog = List.unmodifiable(_catalog.where((s) => s.id != id));
    if (_levels.remove(id) != null) _applyPreview();
    notifyListeners();
  }

  // ---- Persistence -------------------------------------------------------

  /// Persists the current configuration. Returns `true` on success, `false`
  /// if there is no name or no selected sound.
  Future<bool> saveMix() async {
    if (_name.trim().isEmpty || _levels.isEmpty) return false;

    _isSaving = true;
    notifyListeners();

    final mix = _draft();
    if (_editingId == null) {
      await _mixRepository.addMix(mix);
    } else {
      await _mixRepository.updateMix(mix);
    }

    _isSaving = false;
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    // Stop any preview when leaving the screen.
    unawaited(_audio.stop());
    super.dispose();
  }
}
