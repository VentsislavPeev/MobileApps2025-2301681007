import 'dart:convert';

/// Data Layer — Model
///
/// Plain data class representing one saved soundscape: a name plus a flexible
/// set of `soundId -> volume` pairs. A mix can contain a single sound or many;
/// any sound in the catalog can be combined with any other. It knows how to
/// serialize itself to/from the `Map<String, dynamic>` rows that `sqflite`
/// works with (the level map is stored as a JSON string column), and holds no
/// business logic or database knowledge.
class SoundMix {
  /// Primary key. `null` for a mix that has not been persisted yet (presets).
  final int? id;
  final String name;

  /// Maps a sound's database id to its volume (0.0 – 1.0). Only sounds present
  /// in this map are part of the mix; everything else is silent.
  final Map<int, double> levels;

  const SoundMix({
    this.id,
    required this.name,
    required this.levels,
  });

  /// Column names — kept in one place so the model and DB helper agree.
  static const String columnId = 'id';
  static const String columnName = 'name';
  static const String columnLevels = 'soundLevels';

  /// Volume for [soundId], or 0.0 if the sound is not part of this mix.
  double volumeOf(int soundId) => levels[soundId] ?? 0.0;

  /// Converts this object into a row map for `sqflite`. The level map is
  /// encoded as a JSON object string (keys are stringified ids, as JSON
  /// requires string keys).
  Map<String, dynamic> toMap() {
    final jsonLevels = levels.map((id, vol) => MapEntry(id.toString(), vol));
    return {
      columnId: id,
      columnName: name,
      columnLevels: jsonEncode(jsonLevels),
    };
  }

  /// Rebuilds a [SoundMix] from a database row, decoding the JSON level map
  /// back into `int -> double` entries. `num.toDouble()` guards against JSON
  /// decoding a whole number (e.g. `1`) as an int.
  factory SoundMix.fromMap(Map<String, dynamic> map) {
    final decoded =
        jsonDecode(map[columnLevels] as String) as Map<String, dynamic>;
    final levels = decoded.map(
      (key, value) => MapEntry(int.parse(key), (value as num).toDouble()),
    );
    return SoundMix(
      id: map[columnId] as int?,
      name: map[columnName] as String,
      levels: levels,
    );
  }

  SoundMix copyWith({
    int? id,
    String? name,
    Map<int, double>? levels,
  }) {
    return SoundMix(
      id: id ?? this.id,
      name: name ?? this.name,
      levels: levels ?? this.levels,
    );
  }

  @override
  String toString() => 'SoundMix(id: $id, name: $name, levels: $levels)';
}
