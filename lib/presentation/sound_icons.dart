import 'package:flutter/material.dart';

/// UI Layer — helper.
///
/// Maps the `iconName` string stored on a `Sound` to a concrete [IconData].
/// Kept out of the data layer so models stay free of Flutter imports. Unknown
/// names (e.g. from a user-added sound) fall back to a generic music note.
IconData soundIcon(String name) {
  switch (name) {
    case 'water_drop':
      return Icons.water_drop;
    case 'thunderstorm':
      return Icons.thunderstorm;
    case 'local_cafe':
      return Icons.local_cafe;
    case 'waves':
      return Icons.waves;
    case 'flutter_dash':
      return Icons.flutter_dash;
    case 'forest':
      return Icons.forest;
    case 'air':
      return Icons.air;
    case 'nightlight':
      return Icons.nightlight_round;
    default:
      return Icons.music_note;
  }
}

/// The icon names offered when a user creates a new sound, paired with a
/// preview icon for the picker.
const Map<String, IconData> selectableSoundIcons = {
  'music_note': Icons.music_note,
  'water_drop': Icons.water_drop,
  'thunderstorm': Icons.thunderstorm,
  'local_cafe': Icons.local_cafe,
  'waves': Icons.waves,
  'forest': Icons.forest,
  'air': Icons.air,
  'nightlight': Icons.nightlight_round,
};
