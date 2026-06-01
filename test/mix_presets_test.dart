import 'package:flutter_test/flutter_test.dart';
import 'package:eco_echo/data/models/sound_model.dart';
import 'package:eco_echo/domain/presets/mix_presets.dart';

void main() {
  group('MixPresets.resolve', () {
    const fullCatalog = [
      Sound(id: 1, name: 'Rain', assetPath: 'audio/rain.mp3', iconName: 'water_drop', isBuiltIn: true),
      Sound(id: 2, name: 'Cafe', assetPath: 'audio/cafe.mp3', iconName: 'cafe', isBuiltIn: true),
      Sound(id: 3, name: 'Waves', assetPath: 'audio/waves.mp3', iconName: 'waves', isBuiltIn: true),
      Sound(id: 4, name: 'Birds', assetPath: 'audio/birds.mp3', iconName: 'forest', isBuiltIn: true),
      Sound(id: 5, name: 'Birds 2', assetPath: 'audio/birds_2.mp3', iconName: 'forest', isBuiltIn: true),
      Sound(id: 6, name: 'Heavy Rain', assetPath: 'audio/rain_heavy.mp3', iconName: 'thunderstorm', isBuiltIn: true),
    ];

    test('resolves all four presets when full catalog is provided', () {
      final presets = MixPresets.resolve(fullCatalog);
      final names = presets.map((p) => p.name).toSet();
      expect(names, containsAll(['Rainy Cafe', 'Seaside Morning', 'Forest Retreat', 'Cozy Study']));
      expect(presets.length, 4);
    });

    test('all resolved presets have null id', () {
      final presets = MixPresets.resolve(fullCatalog);
      for (final p in presets) {
        expect(p.id, isNull, reason: '${p.name} should have null id');
      }
    });

    test('Rainy Cafe uses correct sound ids and volumes', () {
      final presets = MixPresets.resolve(fullCatalog);
      final rainyCafe = presets.firstWhere((p) => p.name == 'Rainy Cafe');
      expect(rainyCafe.levels[1], closeTo(0.7, 0.001)); // rain
      expect(rainyCafe.levels[2], closeTo(0.5, 0.001)); // cafe
      expect(rainyCafe.levels.length, 2);
    });

    test('Seaside Morning uses correct sound ids and volumes', () {
      final presets = MixPresets.resolve(fullCatalog);
      final seaside = presets.firstWhere((p) => p.name == 'Seaside Morning');
      expect(seaside.levels[3], closeTo(0.8, 0.001)); // waves
      expect(seaside.levels[4], closeTo(0.4, 0.001)); // birds
    });

    test('Forest Retreat uses correct sound ids and volumes', () {
      final presets = MixPresets.resolve(fullCatalog);
      final forest = presets.firstWhere((p) => p.name == 'Forest Retreat');
      expect(forest.levels[5], closeTo(0.7, 0.001)); // birds_2
      expect(forest.levels[1], closeTo(0.3, 0.001)); // rain
    });

    test('Cozy Study uses correct sound ids and volumes', () {
      final presets = MixPresets.resolve(fullCatalog);
      final cozy = presets.firstWhere((p) => p.name == 'Cozy Study');
      expect(cozy.levels[2], closeTo(0.7, 0.001)); // cafe
      expect(cozy.levels[1], closeTo(0.4, 0.001)); // rain
      expect(cozy.levels[4], closeTo(0.2, 0.001)); // birds
      expect(cozy.levels.length, 3);
    });

    test('skips a preset entirely when all its sounds are missing', () {
      // Catalog has only waves — Rainy Cafe, Forest Retreat, Cozy Study
      // each need rain or cafe; only Seaside Morning could partially resolve
      const partial = [
        Sound(id: 3, name: 'Waves', assetPath: 'audio/waves.mp3', iconName: 'waves', isBuiltIn: true),
      ];
      final presets = MixPresets.resolve(partial);
      // No preset requires *only* waves — Seaside Morning also needs birds,
      // so all presets are either partial or empty.
      // Seaside Morning would still appear with just waves.
      final names = presets.map((p) => p.name).toList();
      expect(names.contains('Rainy Cafe'), isFalse);
      expect(names.contains('Forest Retreat'), isFalse);
    });

    test('resolves partial preset when some sounds are missing', () {
      // Only rain is present — Rainy Cafe resolves with one sound
      const partialCatalog = [
        Sound(id: 1, name: 'Rain', assetPath: 'audio/rain.mp3', iconName: 'water_drop', isBuiltIn: true),
      ];
      final presets = MixPresets.resolve(partialCatalog);
      final rainyCafe = presets.firstWhere((p) => p.name == 'Rainy Cafe', orElse: () => throw StateError('not found'));
      // Only rain resolves; cafe is absent
      expect(rainyCafe.levels.containsKey(1), isTrue);
      expect(rainyCafe.levels.length, 1);
    });

    test('returns empty list for empty catalog', () {
      expect(MixPresets.resolve([]), isEmpty);
    });

    test('ignores sounds without an id', () {
      const noId = [
        Sound(name: 'Rain', assetPath: 'audio/rain.mp3', iconName: 'water_drop', isBuiltIn: true),
      ];
      final presets = MixPresets.resolve(noId);
      // Sound has no id, so no preset can reference it — all presets skipped
      // (partial ones with only that asset resolve with 0 sounds → filtered)
      for (final p in presets) {
        expect(p.levels, isEmpty, reason: 'no id means no level entry');
      }
    });
  });
}
