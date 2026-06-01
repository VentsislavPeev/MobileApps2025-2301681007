import 'package:eco_echo/data/local/database_helper.dart';
import 'package:eco_echo/data/models/sound_mix_model.dart';
import 'package:eco_echo/domain/repositories/mix_repository.dart';

/// Data Layer — Repository implementation.
///
/// Concrete [MixRepository] that wraps [DatabaseHelper]. Its single job is to
/// translate between the domain object ([SoundMix]) and the raw row maps the
/// database speaks, so that the rest of the app never touches a `Map` or any
/// `sqflite` API directly.
class MixRepositoryImpl implements MixRepository {
  final DatabaseHelper _databaseHelper;

  /// The helper is injectable so tests can supply a fake/in-memory one.
  MixRepositoryImpl({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  @override
  Future<int> addMix(SoundMix mix) {
    return _databaseHelper.insertMix(mix.toMap());
  }

  @override
  Future<List<SoundMix>> getAllMixes() async {
    final rows = await _databaseHelper.queryAllMixes();
    return rows.map(SoundMix.fromMap).toList();
  }

  @override
  Future<int> updateMix(SoundMix mix) {
    return _databaseHelper.updateMix(mix.toMap());
  }

  @override
  Future<int> deleteMix(int id) {
    return _databaseHelper.deleteMix(id);
  }
}
