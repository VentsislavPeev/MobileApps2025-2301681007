import 'package:flutter_test/flutter_test.dart';

import 'package:eco_echo/data/models/sound_mix_model.dart';
import 'package:eco_echo/data/models/sound_model.dart';
import 'package:eco_echo/domain/repositories/mix_repository.dart';
import 'package:eco_echo/domain/repositories/sound_repository.dart';
import 'package:eco_echo/domain/services/audio_service.dart';
import 'package:eco_echo/domain/services/focus_service.dart';
import 'package:eco_echo/main.dart';

/// In-memory repository so the smoke test never touches the SQLite plugin.
class _FakeMixRepository implements MixRepository {
  @override
  Future<int> addMix(SoundMix mix) async => 1;

  @override
  Future<List<SoundMix>> getAllMixes() async => const [];

  @override
  Future<int> updateMix(SoundMix mix) async => 1;

  @override
  Future<int> deleteMix(int id) async => 1;
}

/// In-memory sound catalog with the two assets the default presets reference.
class _FakeSoundRepository implements SoundRepository {
  @override
  Future<List<Sound>> getAllSounds() async => const [
        Sound(id: 1, name: 'Rain', assetPath: 'audio/rain.mp3', iconName: 'water_drop', isBuiltIn: true),
        Sound(id: 2, name: 'Cafe', assetPath: 'audio/cafe.mp3', iconName: 'local_cafe', isBuiltIn: true),
      ];

  @override
  Future<int> addSound(Sound sound) async => 99;

  @override
  Future<int> deleteSound(int id) async => 1;
}

/// No-op audio service so the smoke test never touches the audioplayers plugin.
class _FakeAudioService implements AudioService {
  @override
  Future<void> playTracks(Map<int, AudioTrack> tracks) async {}

  @override
  Future<void> updateVolumes(Map<int, double> volumes) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

/// No-op focus service so the smoke test never touches the flutter_dnd plugin.
/// Reports the feature as unsupported, so no DND prompt appears in the test.
class _FakeFocusService implements FocusService {
  @override
  Future<bool> get isSupported async => false;

  @override
  Future<bool> get isAvailable async => false;

  @override
  Future<void> requestAccess() async {}

  @override
  Future<void> silenceNotifications() async {}

  @override
  Future<void> restoreNotifications() async {}
}

void main() {
  testWidgets('EcoEcho launches on the Dashboard', (tester) async {
    await tester.pumpWidget(
      EcoEchoApp(
        repositoryOverride: _FakeMixRepository(),
        soundRepositoryOverride: _FakeSoundRepository(),
        audioServiceOverride: _FakeAudioService(),
        focusServiceOverride: _FakeFocusService(),
      ),
    );
    await tester.pumpAndSettle();

    // Core dashboard chrome should be present.
    expect(find.text('EcoEcho'), findsOneWidget);
    expect(find.text('New Mix'), findsOneWidget);
    expect(find.text('Deep Focus Mode'), findsOneWidget);
    // The 'Rainy Cafe' preset resolves (both its sounds are in the catalog).
    // It appears as a preset chip and in the focus-soundscape dropdown.
    expect(find.text('Rainy Cafe'), findsWidgets);
  });
}
