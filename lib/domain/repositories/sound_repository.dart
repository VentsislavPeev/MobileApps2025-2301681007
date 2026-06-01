import 'package:eco_echo/data/models/sound_model.dart';

/// Domain Layer — Repository contract for the sound catalog.
///
/// Defines *what* catalog operations exist without saying *how*. The catalog is
/// user-extendable: built-in sounds are seeded, and users can add their own or
/// delete non-built-in ones. ViewModels depend only on this abstraction.
abstract class SoundRepository {
  /// Returns every available sound (built-ins first).
  Future<List<Sound>> getAllSounds();

  /// Persists a new user sound and returns its generated id.
  Future<int> addSound(Sound sound);

  /// Deletes the sound with [id]. Returns the number of rows affected.
  Future<int> deleteSound(int id);
}
