/// Data Layer — Model
///
/// Plain data class for one available sound in the catalog (e.g. "Rain",
/// "Waves"). Sounds live in the database so users can add their own and delete
/// ones they don't want. Like [SoundMix] it only knows how to serialize itself
/// to/from `sqflite` row maps and holds no business logic.
class Sound {
  /// Primary key. `null` for a sound that has not been persisted yet.
  final int? id;
  final String name;

  /// Where the audio lives. For a bundled asset ([isLocalFile] `false`) this is
  /// a path relative to the `assets/` folder (e.g. `audio/rain.mp3`); for a
  /// user-picked file ([isLocalFile] `true`) it is an absolute filesystem path
  /// from device storage.
  final String assetPath;

  /// Name of the Material icon shown for this sound, resolved to an [IconData]
  /// in the UI layer. Stored as a string so the data layer stays Flutter-free.
  final String iconName;

  /// Built-in sounds are seeded by the app and cannot be deleted by the user.
  final bool isBuiltIn;

  /// Whether [assetPath] points at a file on device storage (picked by the
  /// user) rather than a bundled asset. The audio layer uses this to choose
  /// between a device-file source and an asset source.
  final bool isLocalFile;

  const Sound({
    this.id,
    required this.name,
    required this.assetPath,
    required this.iconName,
    this.isBuiltIn = false,
    this.isLocalFile = false,
  });

  /// Column names — kept in one place so the model and DB helper agree.
  static const String columnId = 'id';
  static const String columnName = 'name';
  static const String columnAssetPath = 'assetPath';
  static const String columnIconName = 'iconName';
  static const String columnIsBuiltIn = 'isBuiltIn';
  static const String columnIsLocalFile = 'isLocalFile';

  Map<String, dynamic> toMap() {
    return {
      columnId: id,
      columnName: name,
      columnAssetPath: assetPath,
      columnIconName: iconName,
      // SQLite has no bool type — store as 0/1.
      columnIsBuiltIn: isBuiltIn ? 1 : 0,
      columnIsLocalFile: isLocalFile ? 1 : 0,
    };
  }

  factory Sound.fromMap(Map<String, dynamic> map) {
    return Sound(
      id: map[columnId] as int?,
      name: map[columnName] as String,
      assetPath: map[columnAssetPath] as String,
      iconName: map[columnIconName] as String,
      isBuiltIn: (map[columnIsBuiltIn] as int) == 1,
      isLocalFile: (map[columnIsLocalFile] as int) == 1,
    );
  }

  Sound copyWith({
    int? id,
    String? name,
    String? assetPath,
    String? iconName,
    bool? isBuiltIn,
    bool? isLocalFile,
  }) {
    return Sound(
      id: id ?? this.id,
      name: name ?? this.name,
      assetPath: assetPath ?? this.assetPath,
      iconName: iconName ?? this.iconName,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      isLocalFile: isLocalFile ?? this.isLocalFile,
    );
  }

  @override
  String toString() =>
      'Sound(id: $id, name: $name, asset: $assetPath, '
      'builtIn: $isBuiltIn, localFile: $isLocalFile)';
}
