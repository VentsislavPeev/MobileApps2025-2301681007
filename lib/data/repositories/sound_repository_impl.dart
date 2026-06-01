import 'package:eco_echo/data/local/database_helper.dart';
import 'package:eco_echo/data/models/sound_model.dart';
import 'package:eco_echo/domain/repositories/sound_repository.dart';

/// Data Layer — Repository implementation.
///
/// Concrete [SoundRepository] that wraps [DatabaseHelper], translating between
/// the [Sound] domain object and the raw row maps the database speaks so the
/// rest of the app never touches a `Map` or any `sqflite` API directly.
class SoundRepositoryImpl implements SoundRepository {
  final DatabaseHelper _databaseHelper;

  /// The helper is injectable so tests can supply a fake/in-memory one.
  SoundRepositoryImpl({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  @override
  Future<List<Sound>> getAllSounds() async {
    final rows = await _databaseHelper.queryAllSounds();
    return rows.map(Sound.fromMap).toList();
  }

  @override
  Future<int> addSound(Sound sound) {
    return _databaseHelper.insertSound(sound.toMap());
  }

  @override
  Future<int> deleteSound(int id) {
    return _databaseHelper.deleteSound(id);
  }
}
