/// Domain Layer — Audio service contract.
///
/// Abstracts *how* sound is produced. The ViewModels depend only on this, so
/// the audio backend (`audioplayers` today) is isolated and swappable/mockable,
/// exactly like the repositories isolate the database.
///
/// A "mix" is an arbitrary set of sounds played together. Because the catalog
/// is data (sounds live in the database), the service is told explicitly which
/// asset to play for each sound id and at what volume — it owns no knowledge of
/// the catalog itself.
abstract class AudioService {
  /// Starts playing each sound in [tracks] on its own looping player.
  ///
  /// [tracks] maps a sound id to a (assetPath, volume) pair. Sounds not present
  /// are silent; any previously-playing sound not in [tracks] is stopped.
  Future<void> playTracks(Map<int, AudioTrack> tracks);

  /// Updates live volumes (0.0–1.0) by sound id without restarting playback —
  /// used for real-time preview while adjusting levels. Ids absent from
  /// [volumes] are left untouched.
  Future<void> updateVolumes(Map<int, double> volumes);

  /// Pauses all tracks.
  Future<void> stop();

  /// Releases native audio resources.
  Future<void> dispose();
}

/// One sound to play: where its audio lives and how loud it should be.
///
/// [assetPath] is a bundled-asset path by default; when [isLocalFile] is true
/// it is an absolute path to a file on device storage instead. The service
/// uses the flag to pick the right source kind without knowing about the
/// catalog or any audio plugin specifics.
class AudioTrack {
  final String assetPath;
  final double volume;
  final bool isLocalFile;

  const AudioTrack({
    required this.assetPath,
    required this.volume,
    this.isLocalFile = false,
  });
}
