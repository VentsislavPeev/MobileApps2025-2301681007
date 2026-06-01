import 'package:flutter_test/flutter_test.dart';
import 'package:eco_echo/data/models/sound_model.dart';
import 'package:eco_echo/data/models/sound_mix_model.dart';

void main() {
  group('Sound', () {
    const sound = Sound(
      id: 1,
      name: 'Rain',
      assetPath: 'audio/rain.mp3',
      iconName: 'water_drop',
      isBuiltIn: true,
    );

    test('default isLocalFile is false', () {
      expect(sound.isLocalFile, isFalse);
    });

    test('toMap encodes booleans as 0/1', () {
      final map = sound.toMap();
      expect(map[Sound.columnId], 1);
      expect(map[Sound.columnName], 'Rain');
      expect(map[Sound.columnAssetPath], 'audio/rain.mp3');
      expect(map[Sound.columnIconName], 'water_drop');
      expect(map[Sound.columnIsBuiltIn], 1);
      expect(map[Sound.columnIsLocalFile], 0);
    });

    test('fromMap round-trips through toMap', () {
      final result = Sound.fromMap(sound.toMap());
      expect(result.id, sound.id);
      expect(result.name, sound.name);
      expect(result.assetPath, sound.assetPath);
      expect(result.iconName, sound.iconName);
      expect(result.isBuiltIn, sound.isBuiltIn);
      expect(result.isLocalFile, sound.isLocalFile);
    });

    test('fromMap decodes isBuiltIn=0 as false', () {
      final map = {
        Sound.columnId: 2,
        Sound.columnName: 'Custom',
        Sound.columnAssetPath: '/storage/sound.mp3',
        Sound.columnIconName: 'music_note',
        Sound.columnIsBuiltIn: 0,
        Sound.columnIsLocalFile: 1,
      };
      final result = Sound.fromMap(map);
      expect(result.isBuiltIn, isFalse);
      expect(result.isLocalFile, isTrue);
    });

    test('copyWith overrides only specified fields', () {
      final copy = sound.copyWith(id: 99, name: 'Heavy Rain');
      expect(copy.id, 99);
      expect(copy.name, 'Heavy Rain');
      expect(copy.assetPath, sound.assetPath);
      expect(copy.isBuiltIn, sound.isBuiltIn);
    });

    test('copyWith with no args returns equivalent object', () {
      final copy = sound.copyWith();
      expect(copy.id, sound.id);
      expect(copy.name, sound.name);
      expect(copy.assetPath, sound.assetPath);
    });

    test('toMap with null id includes null entry', () {
      const unsaved = Sound(
        name: 'Waves',
        assetPath: 'audio/waves.mp3',
        iconName: 'waves',
      );
      final map = unsaved.toMap();
      expect(map[Sound.columnId], isNull);
    });
  });

  group('SoundMix', () {
    const mix = SoundMix(
      id: 5,
      name: 'Study Session',
      levels: {1: 0.7, 2: 0.4},
    );

    test('volumeOf returns level for included sound', () {
      expect(mix.volumeOf(1), 0.7);
      expect(mix.volumeOf(2), 0.4);
    });

    test('volumeOf returns 0.0 for absent sound', () {
      expect(mix.volumeOf(99), 0.0);
    });

    test('toMap serialises levels as JSON string', () {
      final map = mix.toMap();
      expect(map[SoundMix.columnId], 5);
      expect(map[SoundMix.columnName], 'Study Session');
      expect(map[SoundMix.columnLevels], isA<String>());
      // JSON keys are strings
      expect(map[SoundMix.columnLevels], contains('"1"'));
      expect(map[SoundMix.columnLevels], contains('"2"'));
    });

    test('fromMap round-trips through toMap', () {
      final result = SoundMix.fromMap(mix.toMap());
      expect(result.id, mix.id);
      expect(result.name, mix.name);
      expect(result.levels[1], mix.levels[1]);
      expect(result.levels[2], mix.levels[2]);
    });

    test('fromMap handles integer JSON values (no fractional part)', () {
      const intMix = SoundMix(id: 1, name: 'Test', levels: {3: 1.0});
      final result = SoundMix.fromMap(intMix.toMap());
      expect(result.levels[3], 1.0);
    });

    test('fromMap with null id produces null id', () {
      const unsaved = SoundMix(name: 'Preset', levels: {1: 0.5});
      final result = SoundMix.fromMap(unsaved.toMap());
      expect(result.id, isNull);
    });

    test('copyWith overrides only specified fields', () {
      final copy = mix.copyWith(name: 'Deep Work');
      expect(copy.id, mix.id);
      expect(copy.name, 'Deep Work');
      expect(copy.levels, mix.levels);
    });

    test('copyWith levels produces independent map', () {
      final newLevels = {10: 0.9};
      final copy = mix.copyWith(levels: newLevels);
      expect(copy.levels[10], 0.9);
      expect(copy.levels.containsKey(1), isFalse);
    });
  });
}
