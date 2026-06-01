import 'package:flutter_test/flutter_test.dart';
import 'package:eco_echo/data/models/sound_mix_model.dart';
import 'package:eco_echo/data/models/sound_model.dart';
import 'package:eco_echo/domain/repositories/mix_repository.dart';
import 'package:eco_echo/domain/repositories/sound_repository.dart';
import 'package:eco_echo/domain/services/audio_service.dart';
import 'package:eco_echo/presentation/viewmodels/mixer_view_model.dart';

// ---------------------------------------------------------------------------
// Fakes
// ---------------------------------------------------------------------------

class _FakeMixRepository implements MixRepository {
  final List<SoundMix> saved = [];
  final List<SoundMix> updated = [];

  @override
  Future<int> addMix(SoundMix mix) async {
    saved.add(mix);
    return saved.length;
  }

  @override
  Future<List<SoundMix>> getAllMixes() async => List.unmodifiable(saved);

  @override
  Future<int> updateMix(SoundMix mix) async {
    updated.add(mix);
    return 1;
  }

  @override
  Future<int> deleteMix(int id) async => 1;
}

class _FakeSoundRepository implements SoundRepository {
  int _nextId = 100;

  @override
  Future<int> addSound(Sound sound) async => _nextId++;

  @override
  Future<int> deleteSound(int id) async => 1;

  @override
  Future<List<Sound>> getAllSounds() async => [];
}

class _RecordingAudioService implements AudioService {
  final List<Map<int, AudioTrack>> playCallArgs = [];
  int stopCount = 0;

  @override
  Future<void> playTracks(Map<int, AudioTrack> tracks) async {
    playCallArgs.add(Map.unmodifiable(tracks));
  }

  @override
  Future<void> updateVolumes(Map<int, double> volumes) async {}

  @override
  Future<void> stop() async => stopCount++;

  @override
  Future<void> dispose() async {}
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

const _rain = Sound(id: 1, name: 'Rain', assetPath: 'audio/rain.mp3', iconName: 'water_drop', isBuiltIn: true);
const _cafe = Sound(id: 2, name: 'Cafe', assetPath: 'audio/cafe.mp3', iconName: 'cafe', isBuiltIn: true);
const _custom = Sound(id: 10, name: 'My Sound', assetPath: '/sdcard/my.mp3', iconName: 'music_note', isBuiltIn: false, isLocalFile: true);

MixerViewModel _makeVM({
  List<Sound>? catalog,
  _FakeMixRepository? mixRepo,
  _FakeSoundRepository? soundRepo,
  _RecordingAudioService? audio,
}) {
  return MixerViewModel(
    mixRepo ?? _FakeMixRepository(),
    soundRepo ?? _FakeSoundRepository(),
    audio ?? _RecordingAudioService(),
    catalog: catalog ?? [_rain, _cafe],
  );
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('MixerViewModel — initial state', () {
    test('name is empty', () {
      expect(_makeVM().name, '');
    });

    test('no sounds are selected', () {
      final vm = _makeVM();
      expect(vm.isSelected(_rain), isFalse);
      expect(vm.isSelected(_cafe), isFalse);
    });

    test('canSave is false with no name and no sounds', () {
      expect(_makeVM().canSave, isFalse);
    });

    test('isEditing is false before loadMix', () {
      expect(_makeVM().isEditing, isFalse);
    });
  });

  group('MixerViewModel — name', () {
    test('setName updates name and notifies', () {
      final vm = _makeVM();
      var notified = false;
      vm.addListener(() => notified = true);
      vm.setName('Midnight Rain');
      expect(vm.name, 'Midnight Rain');
      expect(notified, isTrue);
    });

    test('canSave remains false with name but no sounds', () {
      final vm = _makeVM();
      vm.setName('Solo');
      expect(vm.canSave, isFalse);
    });
  });

  group('MixerViewModel — toggleSound', () {
    test('selecting a sound adds it with default volume 0.5', () {
      final vm = _makeVM();
      vm.toggleSound(_rain);
      expect(vm.isSelected(_rain), isTrue);
      expect(vm.volumeOf(_rain), 0.5);
    });

    test('toggling a selected sound removes it', () {
      final vm = _makeVM();
      vm.toggleSound(_rain);
      vm.toggleSound(_rain);
      expect(vm.isSelected(_rain), isFalse);
    });

    test('toggling notifies listeners', () {
      final vm = _makeVM();
      var count = 0;
      vm.addListener(() => count++);
      vm.toggleSound(_rain);
      expect(count, 1);
      vm.toggleSound(_rain);
      expect(count, 2);
    });

    test('sound with null id is ignored', () {
      const noId = Sound(name: 'Ghost', assetPath: 'audio/x.mp3', iconName: 'music_note');
      final vm = _makeVM(catalog: [noId]);
      vm.toggleSound(noId);
      expect(vm.isSelected(noId), isFalse);
    });
  });

  group('MixerViewModel — setVolume', () {
    test('updates volume of a selected sound', () {
      final vm = _makeVM();
      vm.toggleSound(_rain);
      vm.setVolume(_rain, 0.9);
      expect(vm.volumeOf(_rain), closeTo(0.9, 0.001));
    });

    test('does nothing for a sound that is not selected', () {
      final vm = _makeVM();
      vm.setVolume(_rain, 0.9);
      expect(vm.volumeOf(_rain), 0.0);
    });

    test('does nothing for a sound with null id', () {
      const noId = Sound(name: 'Ghost', assetPath: 'audio/x.mp3', iconName: 'music_note');
      final vm = _makeVM(catalog: [noId]);
      vm.setVolume(noId, 0.8); // should not throw
      expect(vm.volumeOf(noId), 0.0);
    });
  });

  group('MixerViewModel — canSave', () {
    test('true when name and at least one sound are set', () {
      final vm = _makeVM();
      vm.setName('Test');
      vm.toggleSound(_rain);
      expect(vm.canSave, isTrue);
    });

    test('false when name is whitespace only', () {
      final vm = _makeVM();
      vm.setName('   ');
      vm.toggleSound(_rain);
      expect(vm.canSave, isFalse);
    });
  });

  group('MixerViewModel — loadMix', () {
    test('populates name and levels from an existing mix', () {
      final vm = _makeVM();
      final mix = SoundMix(id: 7, name: 'Existing', levels: {1: 0.6, 2: 0.3});
      vm.loadMix(mix);
      expect(vm.name, 'Existing');
      expect(vm.isSelected(_rain), isTrue);
      expect(vm.volumeOf(_rain), closeTo(0.6, 0.001));
      expect(vm.isEditing, isTrue);
    });

    test('loadMix with null id sets isEditing to false', () {
      final vm = _makeVM();
      final preset = SoundMix(name: 'Preset', levels: {1: 0.5});
      vm.loadMix(preset);
      expect(vm.isEditing, isFalse);
    });

    test('replaces previously loaded mix', () {
      final vm = _makeVM();
      vm.loadMix(SoundMix(id: 1, name: 'Old', levels: {1: 0.8}));
      vm.loadMix(SoundMix(id: 2, name: 'New', levels: {2: 0.4}));
      expect(vm.name, 'New');
      expect(vm.isSelected(_rain), isFalse);
      expect(vm.isSelected(_cafe), isTrue);
    });
  });

  group('MixerViewModel — saveMix', () {
    test('calls addMix for a new mix', () async {
      final repo = _FakeMixRepository();
      final vm = _makeVM(mixRepo: repo);
      vm.setName('Fresh Mix');
      vm.toggleSound(_rain);
      final result = await vm.saveMix();
      expect(result, isTrue);
      expect(repo.saved.length, 1);
      expect(repo.saved.first.name, 'Fresh Mix');
      expect(repo.saved.first.levels[1], closeTo(0.5, 0.001));
    });

    test('calls updateMix when editing an existing mix', () async {
      final repo = _FakeMixRepository();
      final vm = _makeVM(mixRepo: repo);
      vm.loadMix(SoundMix(id: 3, name: 'Old', levels: {1: 0.5}));
      vm.setName('Updated');
      vm.toggleSound(_cafe);
      final result = await vm.saveMix();
      expect(result, isTrue);
      expect(repo.updated.length, 1);
      expect(repo.updated.first.id, 3);
      expect(repo.updated.first.name, 'Updated');
    });

    test('trims whitespace from name before saving', () async {
      final repo = _FakeMixRepository();
      final vm = _makeVM(mixRepo: repo);
      vm.setName('  Trimmed  ');
      vm.toggleSound(_rain);
      await vm.saveMix();
      expect(repo.saved.first.name, 'Trimmed');
    });

    test('returns false and does not save with empty name', () async {
      final repo = _FakeMixRepository();
      final vm = _makeVM(mixRepo: repo);
      vm.toggleSound(_rain);
      final result = await vm.saveMix();
      expect(result, isFalse);
      expect(repo.saved, isEmpty);
    });

    test('returns false and does not save with no sounds selected', () async {
      final repo = _FakeMixRepository();
      final vm = _makeVM(mixRepo: repo);
      vm.setName('Empty Mix');
      final result = await vm.saveMix();
      expect(result, isFalse);
      expect(repo.saved, isEmpty);
    });
  });

  group('MixerViewModel — catalog management', () {
    test('addSound appends to catalog with assigned id', () async {
      final soundRepo = _FakeSoundRepository();
      final vm = _makeVM(soundRepo: soundRepo);
      const newSound = Sound(name: 'Custom', assetPath: '/path/c.mp3', iconName: 'music_note', isLocalFile: true);
      await vm.addSound(newSound);
      expect(vm.catalog.any((s) => s.name == 'Custom'), isTrue);
      expect(vm.catalog.firstWhere((s) => s.name == 'Custom').id, isNotNull);
    });

    test('deleteSound removes sound from catalog', () async {
      final vm = _makeVM(catalog: [_rain, _cafe, _custom]);
      await vm.deleteSound(_custom);
      expect(vm.catalog.any((s) => s.id == 10), isFalse);
    });

    test('deleteSound removes sound from active levels', () async {
      final vm = _makeVM(catalog: [_rain, _cafe, _custom]);
      vm.toggleSound(_custom);
      expect(vm.isSelected(_custom), isTrue);
      await vm.deleteSound(_custom);
      expect(vm.isSelected(_custom), isFalse);
    });

    test('deleteSound ignores built-in sounds', () async {
      final soundRepo = _FakeSoundRepository();
      final vm = _makeVM(catalog: [_rain], soundRepo: soundRepo);
      await vm.deleteSound(_rain);
      expect(vm.catalog.any((s) => s.id == 1), isTrue);
    });

    test('deleteSound ignores sounds with null id', () async {
      const noId = Sound(name: 'Ghost', assetPath: 'audio/x.mp3', iconName: 'music_note');
      final vm = _makeVM(catalog: [noId]);
      await vm.deleteSound(noId); // should not throw
    });
  });

  group('MixerViewModel — audio preview', () {
    test('togglePreview starts playback and sets isPreviewing', () async {
      final audio = _RecordingAudioService();
      final vm = _makeVM(audio: audio);
      vm.toggleSound(_rain);
      await vm.togglePreview();
      expect(vm.isPreviewing, isTrue);
      expect(audio.playCallArgs.length, 1);
    });

    test('togglePreview twice stops playback', () async {
      final audio = _RecordingAudioService();
      final vm = _makeVM(audio: audio);
      vm.toggleSound(_rain);
      await vm.togglePreview();
      await vm.togglePreview();
      expect(vm.isPreviewing, isFalse);
      expect(audio.stopCount, 1);
    });

    test('changing volume while previewing re-plays tracks', () async {
      final audio = _RecordingAudioService();
      final vm = _makeVM(audio: audio);
      vm.toggleSound(_rain);
      await vm.togglePreview();
      vm.setVolume(_rain, 0.9);
      // One call for togglePreview, one for setVolume re-sync
      expect(audio.playCallArgs.length, greaterThanOrEqualTo(2));
    });

    test('toggling a sound while previewing re-plays tracks', () async {
      final audio = _RecordingAudioService();
      final vm = _makeVM(audio: audio);
      vm.toggleSound(_rain);
      await vm.togglePreview();
      final callsBefore = audio.playCallArgs.length;
      vm.toggleSound(_cafe);
      expect(audio.playCallArgs.length, greaterThan(callsBefore));
    });

    test('dispose stops audio', () async {
      final audio = _RecordingAudioService();
      final vm = _makeVM(audio: audio);
      vm.toggleSound(_rain);
      await vm.togglePreview();
      vm.dispose();
      // dispose calls audio.stop()
      expect(audio.stopCount, greaterThanOrEqualTo(1));
    });
  });
}
