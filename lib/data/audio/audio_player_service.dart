import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import 'package:eco_echo/domain/services/audio_service.dart';

/// Data Layer — Audio service implementation.
///
/// Runs one looping [AudioPlayer] per sound id, created on demand. Several
/// players play at once and mix together; each player's volume is the level the
/// user set for that sound. A "mix" is just a set of these volumes applied at
/// once, so any combination of sounds — or a single sound — works the same way.
class AudioPlayerService implements AudioService {
  /// Active players keyed by sound id, with the asset each is loaded with so we
  /// can detect when a slot needs to switch to a different asset.
  final Map<int, _Track> _players = {};

  bool _contextConfigured = false;

  /// By default every [AudioPlayer] requests exclusive audio focus, so starting
  /// one sound pauses/ducks the others and only a single track is ever audible.
  /// A mix needs them to overlap, so configure a global context that lets
  /// players share the output: no audio-focus grab on Android, and
  /// `mixWithOthers` on iOS. Set once before the first playback.
  Future<void> _ensureMixableContext() async {
    if (_contextConfigured) return;
    await AudioPlayer.global.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: false,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          // Don't take focus from / pause the other players in the mix.
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: {AVAudioSessionOptions.mixWithOthers},
        ),
      ),
    );
    _contextConfigured = true;
  }

  @override
  Future<void> playTracks(Map<int, AudioTrack> tracks) async {
    await _ensureMixableContext();

    // Stop and release any sound that is no longer part of the mix.
    final removed =
        _players.keys.where((id) => !tracks.containsKey(id)).toList();
    for (final id in removed) {
      await _players.remove(id)!.dispose();
    }

    final ops = <Future<void>>[];
    for (final entry in tracks.entries) {
      ops.add(_playOne(entry.key, entry.value));
    }
    await Future.wait(ops);
  }

  Future<void> _playOne(int id, AudioTrack track) async {
    var slot = _players[id];

    // Create the player, or recreate it if this id now points at a new source.
    if (slot == null ||
        slot.assetPath != track.assetPath ||
        slot.isLocalFile != track.isLocalFile) {
      if (slot != null) await slot.dispose();
      final player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      // Safety net: some platforms don't honour loop mode when the source was
      // primed via setSource while paused, so restart explicitly on complete.
      final sub = player.onPlayerComplete.listen((_) {
        player.seek(Duration.zero);
        player.resume();
      });
      // A user-picked sound lives on device storage; a built-in/added asset
      // ships in the bundle. The flag, not the path, decides the source kind.
      final source = track.isLocalFile
          ? DeviceFileSource(track.assetPath)
          : AssetSource(track.assetPath);
      await player.setSource(source);
      slot = _Track(
        player: player,
        assetPath: track.assetPath,
        isLocalFile: track.isLocalFile,
        completeSub: sub,
      );
      _players[id] = slot;
    }

    await slot.player.setVolume(track.volume);
    // playTracks always (re)starts the mix from the beginning. Seeking to zero
    // first makes a play→pause→play cycle reliable: after a pause the player
    // can be left at end-of-source, where a bare resume() is a no-op.
    await slot.player.seek(Duration.zero);
    await slot.player.resume();
  }

  @override
  Future<void> updateVolumes(Map<int, double> volumes) async {
    final ops = <Future<void>>[];
    for (final entry in volumes.entries) {
      final slot = _players[entry.key];
      if (slot != null) ops.add(slot.player.setVolume(entry.value));
    }
    await Future.wait(ops);
  }

  @override
  Future<void> stop() async {
    await Future.wait(_players.values.map((t) => t.player.pause()));
  }

  @override
  Future<void> dispose() async {
    await Future.wait(_players.values.map((t) => t.dispose()));
    _players.clear();
  }
}

/// An active player, the asset it is currently loaded with, and the
/// completion-listener subscription that keeps it looping.
class _Track {
  final AudioPlayer player;
  final String assetPath;
  final bool isLocalFile;
  final StreamSubscription<void> completeSub;

  _Track({
    required this.player,
    required this.assetPath,
    required this.isLocalFile,
    required this.completeSub,
  });

  /// Cancels the loop listener and releases the native player.
  Future<void> dispose() async {
    await completeSub.cancel();
    await player.dispose();
  }
}
