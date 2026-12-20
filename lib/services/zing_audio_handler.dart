import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../song_data.dart';

/// Bridges Zing Music's AudioPlayer to Android's media notification and
/// lock-screen controls. The same player instance is shared with
/// MusicController so remote controls affect the active playback session.
class ZingAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  ZingAudioHandler() : player = AudioPlayer() {
    _bindPlayerStreams();
  }

  static ZingAudioHandler? instance;

  AudioPlayer player;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;
  Timer? _positionUpdateTimer;

  Future<void> Function()? _onNext;
  Future<void> Function()? _onPrevious;
  Future<void> Function()? _onStop;
  Future<void> Function(int index)? _onQueueItem;
  Future<void> Function()? _onPlay;
  Future<void> Function()? _onPause;

  Duration _lastPosition = Duration.zero;
  Duration _lastDuration = Duration.zero;
  PlayerState _lastPlayerState = PlayerState.stopped;
  double _speed = 1.0;
  int _queueIndex = 0;
  int _queueLength = 0;
  String? _activeMediaId;

  static const Duration _remoteSeekStep = Duration(seconds: 15);

  void _bindPlayerStreams() {
    _playerStateSubscription = player.onPlayerStateChanged.listen((state) {
      _lastPlayerState = state;
      _publishState(state);
    });

    _positionSubscription = player.onPositionChanged.listen((position) {
      _lastPosition = position;
      _positionUpdateTimer ??= Timer(const Duration(milliseconds: 500), () {
        _positionUpdateTimer = null;
        _publishState(_lastPlayerState);
      });
    });

    _durationSubscription = player.onDurationChanged.listen((duration) {
      _lastDuration = duration;
      _publishState(_lastPlayerState);
    });
  }

  /// Hands the media session over to the incoming player after a crossfade.
  /// The caller owns disposal of the old player.
  Future<void> replacePlayer(AudioPlayer nextPlayer) async {
    await _playerStateSubscription?.cancel();
    await _positionSubscription?.cancel();
    await _durationSubscription?.cancel();
    _positionUpdateTimer?.cancel();
    _positionUpdateTimer = null;

    player = nextPlayer;
    _lastPosition = await player.getCurrentPosition() ?? Duration.zero;
    _lastDuration = await player.getDuration() ?? Duration.zero;
    _lastPlayerState = PlayerState.playing;
    _bindPlayerStreams();
    _publishState(_lastPlayerState);
  }

  static Future<void> initialize() async {
    if (instance != null) return;

    final handler = await AudioService.init(
      builder: () {
        final created = ZingAudioHandler();
        instance = created;
        return created;
      },
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.zingmusic.v2.channel.audio',
        androidNotificationChannelName: 'Zing Music Playback',
        androidNotificationChannelDescription:
            'Music currently playing in Zing Music',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
        preloadArtwork: true,
        artDownscaleWidth: 512,
        artDownscaleHeight: 512,
        fastForwardInterval: Duration(seconds: 15),
        rewindInterval: Duration(seconds: 15),
      ),
    );

    instance = handler;
    if (instance == null) {
      throw StateError('ZingAudioHandler could not be initialized.');
    }
  }

  void attachQueueCallbacks({
    required Future<void> Function() onNext,
    required Future<void> Function() onPrevious,
    required Future<void> Function() onStop,
    required Future<void> Function(int index) onQueueItem,
    Future<void> Function()? onPlay,
    Future<void> Function()? onPause,
  }) {
    _onNext = onNext;
    _onPrevious = onPrevious;
    _onStop = onStop;
    _onQueueItem = onQueueItem;
    _onPlay = onPlay;
    _onPause = onPause;
  }

  void setCurrentSong(SongInfo song) {
    _activeMediaId = song.id;
    _lastPosition = Duration.zero;
    _lastDuration = song.duration;

    // Publish text metadata immediately; artwork is attached as soon as the
    // local image has been resolved/copied to a file URI.
    mediaItem.add(_createMediaItem(song));
    _publishState(_lastPlayerState);
    unawaited(_attachArtwork(song));
  }

  MediaItem _createMediaItem(SongInfo song, {Uri? artUri}) {
    return MediaItem(
      id: song.id,
      title: song.title,
      artist: song.artist,
      album: song.album,
      duration: song.duration,
      artUri: artUri,
    );
  }

  Future<void> _attachArtwork(SongInfo song) async {
    try {
      final artUri = await _resolveArtworkUri(song);
      if (artUri == null || _activeMediaId != song.id) return;
      mediaItem.add(_createMediaItem(song, artUri: artUri));
    } catch (error) {
      debugPrint('LOCK SCREEN ARTWORK LOAD ERROR: $error');
    }
  }

  Future<Uri?> _resolveArtworkUri(SongInfo song) async {
    final artworkPath = song.albumArt.trim();
    if (artworkPath.isEmpty) return null;

    // Imported artwork already lives in the app's private storage.
    if (song.isImported) {
      final artworkFile = File(artworkPath);
      return await artworkFile.exists() ? artworkFile.uri : null;
    }

    // Android's media notification needs a file URI rather than a Flutter
    // asset key, so copy bundled artwork into the app's temporary directory.
    final asset = await rootBundle.load(artworkPath);
    final directory = await getTemporaryDirectory();
    final safeId = song.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final extension = artworkPath.contains('.')
        ? artworkPath.split('.').last.toLowerCase()
        : 'jpg';
    final artworkFile = File(
      '${directory.path}${Platform.pathSeparator}zing_art_$safeId.$extension',
    );

    if (!await artworkFile.exists() ||
        await artworkFile.length() != asset.lengthInBytes) {
      final bytes = asset.buffer.asUint8List(
        asset.offsetInBytes,
        asset.lengthInBytes,
      );
      await artworkFile.writeAsBytes(bytes, flush: true);
    }
    return artworkFile.uri;
  }

  void updateSongQueue(List<SongInfo> songs, {required int currentIndex}) {
    final items = songs
        .map(
          (song) => MediaItem(
            id: song.id,
            title: song.title,
            artist: song.artist,
            album: song.album,
            duration: song.duration,
          ),
        )
        .toList(growable: false);

    _queueLength = items.length;
    _queueIndex = items.isEmpty
        ? 0
        : currentIndex.clamp(0, items.length - 1).toInt();
    queue.add(items);
    _publishState(_lastPlayerState);
  }

  void updatePlaybackModes({
    required bool shuffled,
    required bool repeatAll,
    required bool repeatOne,
  }) {
    playbackState.add(
      playbackState.value.copyWith(
        shuffleMode: shuffled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        repeatMode: repeatOne
            ? AudioServiceRepeatMode.one
            : repeatAll
                ? AudioServiceRepeatMode.all
                : AudioServiceRepeatMode.none,
      ),
    );
  }

  Future<void> setPlaybackSpeed(double speed) async {
    _speed = speed;
    playbackState.add(playbackState.value.copyWith(speed: speed));
  }

  @override
  Future<void> play() async {
    final callback = _onPlay;
    if (callback != null) {
      await callback();
    } else {
      await player.resume();
    }
  }

  @override
  Future<void> pause() async {
    final callback = _onPause;
    if (callback != null) {
      await callback();
    } else {
      await player.pause();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    final safePosition = position < Duration.zero
        ? Duration.zero
        : (_lastDuration > Duration.zero && position > _lastDuration
            ? _lastDuration
            : position);
    _lastPosition = safePosition;
    await player.seek(safePosition);
    _publishState(_lastPlayerState);
  }

  @override
  Future<void> fastForward() => seek(_lastPosition + _remoteSeekStep);

  @override
  Future<void> rewind() {
    final target = _lastPosition - _remoteSeekStep;
    return seek(target < Duration.zero ? Duration.zero : target);
  }

  @override
  Future<void> skipToNext() async {
    final callback = _onNext;
    if (callback != null) await callback();
  }

  @override
  Future<void> skipToPrevious() async {
    final callback = _onPrevious;
    if (callback != null) await callback();
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _queueLength) return;
    final callback = _onQueueItem;
    if (callback != null) await callback(index);
  }

  @override
  Future<void> stop() async {
    final callback = _onStop;
    if (callback != null) {
      await callback();
    } else {
      await player.stop();
    }

    _lastPosition = Duration.zero;
    _lastPlayerState = PlayerState.stopped;
    playbackState.add(
      playbackState.value.copyWith(
        controls: const [MediaControl.play],
        playing: false,
        processingState: AudioProcessingState.idle,
        updatePosition: Duration.zero,
      ),
    );
    await super.stop();
  }

  void _publishState(PlayerState state) {
    final isPlaying = state == PlayerState.playing;
    final processingState = switch (state) {
      PlayerState.completed => AudioProcessingState.completed,
      PlayerState.stopped || PlayerState.disposed => AudioProcessingState.idle,
      PlayerState.playing || PlayerState.paused => AudioProcessingState.ready,
    };

    playbackState.add(
      PlaybackState(
        // Expanded controls: rewind, previous, play/pause, next, forward, stop.
        // Compact Android notification keeps the three most useful actions.
        controls: [
          MediaControl.rewind,
          MediaControl.skipToPrevious,
          isPlaying ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.fastForward,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [1, 2, 3],
        processingState: processingState,
        playing: isPlaying,
        updatePosition: _lastPosition,
        updateTime: DateTime.now(),
        speed: _speed,
        queueIndex: _queueIndex,
      ),
    );
  }

  /// Called only when the AudioService is shutting down, not on a UI rebuild.
  Future<void> disposeHandler() async {
    await _playerStateSubscription?.cancel();
    await _positionSubscription?.cancel();
    await _durationSubscription?.cancel();
    _positionUpdateTimer?.cancel();
    await player.dispose();
  }
}
