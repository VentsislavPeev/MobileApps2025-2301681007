import 'package:eco_echo/data/models/sound_mix_model.dart';

/// Domain Layer — Repository contract.
///
/// Defines *what* persistence operations exist without saying *how* they are
/// implemented. The presentation layer (ViewModels) depends only on this
/// abstraction, so the data source (SQLite today, a REST API tomorrow) can be
/// replaced or mocked without touching any ViewModel or UI code.
abstract class MixRepository {
  /// Persists a new mix and returns its generated id.
  Future<int> addMix(SoundMix mix);

  /// Returns all saved mixes (newest first).
  Future<List<SoundMix>> getAllMixes();

  /// Updates an existing mix. Returns the number of rows affected.
  Future<int> updateMix(SoundMix mix);

  /// Deletes the mix with [id]. Returns the number of rows affected.
  Future<int> deleteMix(int id);
}
