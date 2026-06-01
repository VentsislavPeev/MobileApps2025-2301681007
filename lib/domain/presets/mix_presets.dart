import 'package:eco_echo/data/models/sound_mix_model.dart';
import 'package:eco_echo/data/models/sound_model.dart';

/// Domain Layer — built-in presets.
///
/// Ready-made soundscapes shipped with the app. Because sound ids are assigned
/// by the database at seed time (and aren't known at compile time), a preset is
/// described by *asset path* -> volume. [resolve] turns that into a concrete
/// [SoundMix] (with `null` id, since presets live in code, not the database)
/// once the real sound catalog is loaded.
class MixPresets {
  const MixPresets._();

  /// asset path -> volume, per preset. Asset paths must match the built-in
  /// sounds seeded in `DatabaseHelper`.
  static const Map<String, Map<String, double>> _definitions = {
    'Rainy Cafe': {
      'audio/rain.mp3': 0.7,
      'audio/cafe.mp3': 0.5,
    },
'Seaside Morning': {
      'audio/waves.mp3': 0.8,
      'audio/birds.mp3': 0.4,
    },
    'Forest Retreat': {
      'audio/birds_2.mp3': 0.7,
      'audio/rain.mp3': 0.3,
    },
    'Cozy Study': {
      'audio/cafe.mp3': 0.7,
      'audio/rain.mp3': 0.4,
      'audio/birds.mp3': 0.2,
    },
  };

  /// Resolves the preset definitions against the loaded [catalog], skipping any
  /// sound whose asset is missing from the catalog (e.g. user deleted it).
  static List<SoundMix> resolve(List<Sound> catalog) {
    final idByAsset = {
      for (final sound in catalog)
        if (sound.id != null) sound.assetPath: sound.id!,
    };

    final result = <SoundMix>[];
    _definitions.forEach((name, levelsByAsset) {
      final levels = <int, double>{};
      levelsByAsset.forEach((asset, volume) {
        final id = idByAsset[asset];
        if (id != null) levels[id] = volume;
      });
      if (levels.isNotEmpty) {
        result.add(SoundMix(name: name, levels: levels));
      }
    });
    return result;
  }
}
