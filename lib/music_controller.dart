import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'database/database_helper.dart';
import 'services/zing_audio_handler.dart';
import 'song_data.dart';

enum RepeatMode { off, all, one }

class MusicController extends ChangeNotifier {
  late AudioPlayer _audioPlayer;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;
  StreamSubscription<void>? _completionSubscription;

  // Crossfade uses a second AudioPlayer so the outgoing and incoming tracks
  // can overlap. It is opt-in to preserve the existing playback behaviour.
  AudioPlayer? _crossfadePlayer;
  Timer? _crossfadeTimer;
  bool _crossfadeEnabled = false;
  Duration _crossfadeDuration = const Duration(seconds: 5);
  Duration _activeCrossfadeDuration = Duration.zero;
  bool _crossfadeInProgress = false;
  bool _crossfadeFinishing = false;
  bool _crossfadePausedByUser = false;
  bool _crossfadeTickRunning = false;
  int _crossfadeElapsedMs = 0;
  double _crossfadeProgress = 0.0;
  SongInfo? _crossfadeTargetSong;
  String? _crossfadeAttemptedForSongId;
  ZingAudioHandler? get _backgroundHandler => ZingAudioHandler.instance;
  final Random _random = Random();
  Timer? _sleepTimer;
  DateTime? _sleepTimerEndsAt;
  String? _sleepTimerTrackId;

  SongInfo? _currentSong;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 1.0;
  double _playbackRate = 1.0;
  bool _playbackCommandInProgress = false;
  bool _isShuffled = false;
  bool _autoPlayNext = true;
  bool _shuffleOnStart = false;
  bool _playbackPreferencesLoaded = false;
  RepeatMode _repeatMode = RepeatMode.off;
  List<SongInfo> _queue = List<SongInfo>.from(songs6);
  int _queueIndex = 0;
  List<SongInfo> _importedSongs = [];
  List<String> _likedSongOrder = [];

  SongInfo? get currentSong => _currentSong;
  bool get isPlaying => _isPlaying;
  Duration get position => _position;
  Duration get duration => _duration;
  Stream<Duration> get positionStream => _audioPlayer.onPositionChanged;
  double get volume => _volume;
  double get playbackRate => _playbackRate;
  bool get crossfadeEnabled => _crossfadeEnabled;
  Duration get crossfadeDuration => _crossfadeDuration;
  bool get isCrossfadeInProgress => _crossfadeInProgress;
  String get currentTitle => _currentSong?.title ?? 'No song selected';
  String get currentArtist => _currentSong?.artist ?? '';
  bool get isShuffled => _isShuffled;
  bool get autoPlayNext => _autoPlayNext;
  bool get shuffleOnStart => _shuffleOnStart;
  RepeatMode get repeatMode => _repeatMode;
  bool get isRepeatOff => _repeatMode == RepeatMode.off;
  bool get isRepeatOne => _repeatMode == RepeatMode.one;
  String get repeatModeLabel => _repeatMode.name;
  List<SongInfo> get queue => List.unmodifiable(_queue);
  int get queueIndex => _queueIndex;
  bool get isSleepTimerActive =>
      _sleepTimerEndsAt != null || _sleepTimerTrackId != null;
  bool get sleepTimerEndsAfterCurrentSong => _sleepTimerTrackId != null;
  Duration get sleepTimerRemaining {
    final end = _sleepTimerEndsAt;
    if (end == null) return Duration.zero;
    final remaining = end.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }
  int get upcomingQueueStartIndex => _currentSong == null
      ? 0
      : (_queueIndex + 1).clamp(0, _queue.length).toInt();
  List<SongInfo> get upcomingQueue => List.unmodifiable(
        _queue.skip(upcomingQueueStartIndex),
      );
  List<SongInfo> get importedSongs => List.unmodifiable(_importedSongs);
  List<SongInfo> get allSongs => List.unmodifiable([...songs6, ..._importedSongs]);
  List<SongInfo> get likedSongs {
    final byId = {for (final song in allSongs) song.id: song};
    return _likedSongOrder.map((id) => byId[id]).whereType<SongInfo>().toList(growable: false);
  }

  bool isSongLiked(SongInfo song) => _likedSongOrder.contains(song.id);

  double get progress => _duration.inMilliseconds > 0
      ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
      : 0.0;

  MusicController() {
    _audioPlayer = _backgroundHandler?.player ?? AudioPlayer();
    _backgroundHandler?.attachQueueCallbacks(
      onNext: playNext,
      onPrevious: playPrevious,
      onStop: stop,
      onQueueItem: playQueueIndex,
      onPlay: () => _setPlayingFromRemote(true),
      onPause: () => _setPlayingFromRemote(false),
    );
    _syncBackgroundQueue();
    _initPlayer();
    unawaited(_loadPlaybackPreferences());
    refreshImportedSongs();
    refreshLikedSongs();
  }

  void _syncBackgroundQueue() {
    final handler = _backgroundHandler;
    if (handler == null) return;
    handler.updateSongQueue(_queue, currentIndex: _queueIndex);
    handler.updatePlaybackModes(
      shuffled: _isShuffled,
      repeatAll: _repeatMode == RepeatMode.all,
      repeatOne: _repeatMode == RepeatMode.one,
    );
  }

  Future<void> _loadPlaybackPreferences({bool notify = true}) async {
    try {
      final preferences = await DatabaseHelper.instance.getPlaybackPreferences();
      _autoPlayNext = (preferences['auto_play_next'] as num? ?? 1) != 0;
      _shuffleOnStart = (preferences['shuffle_on_start'] as num? ?? 0) != 0;
      _playbackRate = (preferences['playback_speed'] as num? ?? 1.0)
          .toDouble()
          .clamp(0.5, 2.0)
          .toDouble();
      _crossfadeEnabled = (preferences['crossfade_enabled'] as num? ?? 0) != 0;
      final seconds = (preferences['crossfade_seconds'] as num? ?? 5).toInt();
      _crossfadeDuration = Duration(
        seconds: [3, 5, 8, 10].contains(seconds) ? seconds : 5,
      );
      final repeatName = preferences['repeat_mode']?.toString() ?? 'off';
      _repeatMode = RepeatMode.values.firstWhere(
        (mode) => mode.name == repeatName,
        orElse: () => RepeatMode.off,
      );
      _playbackPreferencesLoaded = true;

      try {
        await _audioPlayer.setPlaybackRate(_playbackRate);
        await _backgroundHandler?.setPlaybackSpeed(_playbackRate);
      } catch (error) {
        debugPrint('SAVED PLAYBACK SPEED APPLY ERROR: $error');
      }
      _syncBackgroundQueue();
      if (notify) notifyListeners();
    } catch (error) {
      debugPrint('PLAYBACK PREFERENCES LOAD ERROR: $error');
    }
  }

  Future<void> _persistPlaybackPreferences() async {
    if (!_playbackPreferencesLoaded) return;
    try {
      await DatabaseHelper.instance.savePlaybackPreferences(
        autoPlayNext: _autoPlayNext,
        shuffleOnStart: _shuffleOnStart,
        playbackSpeed: _playbackRate,
        crossfadeEnabled: _crossfadeEnabled,
        crossfadeSeconds: _crossfadeDuration.inSeconds,
        repeatMode: _repeatMode.name,
      );
    } catch (error) {
      debugPrint('PLAYBACK PREFERENCES SAVE ERROR: $error');
    }
  }

  Future<void> applyPlaybackPreferences({
    required bool autoPlayNext,
    required bool shuffleOnStart,
    required double playbackSpeed,
    required bool crossfadeEnabled,
    required int crossfadeSeconds,
    required String repeatMode,
    bool persist = true,
  }) async {
    final safeSpeed = playbackSpeed.clamp(0.5, 2.0).toDouble();
    final safeSeconds = [3, 5, 8, 10].contains(crossfadeSeconds)
        ? crossfadeSeconds
        : 5;
    final safeRepeatMode = ['off', 'all', 'one'].contains(repeatMode)
        ? repeatMode
        : 'off';

    if (persist) {
      await DatabaseHelper.instance.savePlaybackPreferences(
        autoPlayNext: autoPlayNext,
        shuffleOnStart: shuffleOnStart,
        playbackSpeed: safeSpeed,
        crossfadeEnabled: crossfadeEnabled,
        crossfadeSeconds: safeSeconds,
        repeatMode: safeRepeatMode,
      );
    }

    _autoPlayNext = autoPlayNext;
    _shuffleOnStart = shuffleOnStart;
    _playbackRate = safeSpeed;
    _crossfadeEnabled = crossfadeEnabled;
    _crossfadeDuration = Duration(seconds: safeSeconds);
    _repeatMode = RepeatMode.values.firstWhere(
      (mode) => mode.name == safeRepeatMode,
      orElse: () => RepeatMode.off,
    );
    _playbackPreferencesLoaded = true;

    if ((!_crossfadeEnabled || !_autoPlayNext) && _crossfadeInProgress) {
      await _cancelCrossfade();
    }
    try {
      await _audioPlayer.setPlaybackRate(_playbackRate);
      await _backgroundHandler?.setPlaybackSpeed(_playbackRate);
      final incoming = _crossfadePlayer;
      if (_crossfadeInProgress && incoming != null) {
        await incoming.setPlaybackRate(_playbackRate);
      }
    } catch (error) {
      debugPrint('PLAYBACK PREFERENCE APPLY ERROR: $error');
    }
    _syncBackgroundQueue();
    notifyListeners();
  }

  /// Clears profile-specific playback state and reloads the active profile's
  /// imported tracks after a local profile switch.
  Future<void> resetForProfileSwitch() async {
    _clearSleepTimer(notify: false);
    await _cancelCrossfade();
    try {
      await _audioPlayer.stop();
    } catch (error) {
      debugPrint('STOP AUDIO DURING PROFILE SWITCH ERROR: $error');
    }

    _currentSong = null;
    _isPlaying = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    _importedSongs = [];
    _queue = List<SongInfo>.from(songs6);
    _queueIndex = 0;
    _syncBackgroundQueue();
    notifyListeners();

    await _loadPlaybackPreferences();
    await refreshImportedSongs();
    await refreshLikedSongs();
  }

  Future<void> refreshImportedSongs() async {
    try {
      final rows = await DatabaseHelper.instance.getImportedTracks();
      _importedSongs = rows.map(SongInfo.fromImportedMap).toList();
      // Refresh stale queue entries (for example after replacing an imported
      // file), then append any newly imported tracks without resetting playback.
      final latestById = {for (final song in _importedSongs) song.id: song};

      // Remove imported queue entries that no longer exist in SQLite, and
      // replace surviving entries with their latest metadata/artwork paths.
      _queue = _queue
          .where((item) => !item.isImported || latestById.containsKey(item.id))
          .map((item) => item.isImported ? latestById[item.id]! : item)
          .toList();

      // Keep the built-in catalogue available and append newly imported songs.
      for (final song in _importedSongs) {
        if (!_queue.any((item) => item.id == song.id)) _queue.add(song);
      }

      // Refresh the current song object after metadata or artwork edits.
      if (_currentSong?.isImported == true) {
        _currentSong = latestById[_currentSong!.id] ?? _currentSong;
      }

      if (_queue.isEmpty) _queue = List<SongInfo>.from(songs6);
      if (_queueIndex >= _queue.length) _queueIndex = _queue.length - 1;
      if (_queueIndex < 0) _queueIndex = 0;
      _syncBackgroundQueue();
      notifyListeners();
    } catch (error) {
      debugPrint('IMPORTED MUSIC LOAD ERROR: $error');
    }
  }


  /// Removes a deleted imported track from playback state and the queue.
  /// Built-in songs are never removed through the imported music manager.
  Future<void> removeImportedSong(int databaseId) async {
    final songId = 'imported_$databaseId';
    final wasCurrentSong = _currentSong?.id == songId;

    if (wasCurrentSong || _crossfadeTargetSong?.id == songId) {
      await _cancelCrossfade();
    }

    if (wasCurrentSong) {
      await _audioPlayer.stop();
      _currentSong = null;
      _isPlaying = false;
      _position = Duration.zero;
      _duration = Duration.zero;
    }

    _queue.removeWhere((song) => song.id == songId);
    if (_queue.isEmpty) {
      _queue = List<SongInfo>.from(songs6);
      _queueIndex = 0;
    } else {
      if (_currentSong != null) {
        final currentIndex = _queue.indexWhere((song) => song.id == _currentSong!.id);
        _queueIndex = currentIndex >= 0 ? currentIndex : 0;
      } else if (_queueIndex >= _queue.length) {
        _queueIndex = _queue.length - 1;
      }
      if (_queueIndex < 0) _queueIndex = 0;
    }

    await refreshImportedSongs();
    await refreshLikedSongs();
    notifyListeners();
  }

  Future<void> refreshLikedSongs() async {
    try {
      final rows = await DatabaseHelper.instance.getLikedSongs();
      _likedSongOrder = rows
          .map((row) => row['song_key']?.toString() ?? '')
          .where((key) => key.isNotEmpty)
          .toList(growable: false);
      notifyListeners();
    } catch (error) {
      debugPrint('LIKED SONGS LOAD ERROR: $error');
    }
  }

  /// Persists a like for the active local profile. The database operation is
  /// completed before the UI state changes, so the heart never lies.
  Future<bool> toggleSongLike(SongInfo song) async {
    final liked = await DatabaseHelper.instance.toggleLikedSong(
      songKey: song.id,
      title: song.title,
      artist: song.artist,
      album: song.album,
      genre: song.genre,
      durationMs: song.duration.inMilliseconds,
      isImported: song.isImported,
    );

    if (liked) {
      _likedSongOrder = [
        song.id,
        ..._likedSongOrder.where((id) => id != song.id),
      ];
    } else {
      _likedSongOrder = _likedSongOrder.where((id) => id != song.id).toList();
    }
    notifyListeners();
    return liked;
  }

  Future<void> removeSongFromLiked(String songKey) async {
    await DatabaseHelper.instance.removeLikedSong(songKey);
    _likedSongOrder = _likedSongOrder.where((id) => id != songKey).toList();
    notifyListeners();
  }

  /// Plays the supplied collection as its own queue, rather than mixing in
  /// unrelated songs from the main catalogue.
  Future<void> playCollection(
    List<SongInfo> songs, {
    bool? shuffle,
    SongInfo? startSong,
  }) async {
    if (songs.isEmpty) return;
    final shouldShuffle = shuffle ?? _shuffleOnStart;
    _queue = List<SongInfo>.from(songs);
    if (shouldShuffle && _queue.length > 1) {
      _queue.shuffle(_random);
    }
    final requestedIndex = startSong == null
        ? -1
        : _queue.indexWhere((song) => song.id == startSong.id);
    _queueIndex = requestedIndex >= 0 ? requestedIndex : 0;
    // Shuffle once at queue creation so each track is still played once
    // before the queue reaches its end. The active Shuffle toggle remains
    // reserved for dynamic random-next behaviour.
    _isShuffled = false;
    _syncBackgroundQueue();
    await _startSong(_queue[_queueIndex]);
  }

  void _initPlayer() {
    _bindPlayerStreams();
  }

  void _bindPlayerStreams() {
    _playerStateSubscription = _audioPlayer.onPlayerStateChanged.listen((state) {
      // During an overlap the outgoing player may finish naturally. The
      // incoming player is already audible, so do not mark the session paused.
      if (_crossfadeInProgress && state != PlayerState.playing) return;
      final nextIsPlaying = state == PlayerState.playing;
      if (_isPlaying != nextIsPlaying) {
        _isPlaying = nextIsPlaying;
        notifyListeners();
      }
    });

    _positionSubscription = _audioPlayer.onPositionChanged.listen((pos) {
      _position = pos;
      if (_crossfadeEnabled && !_crossfadeInProgress) {
        unawaited(_maybeStartCrossfade(pos));
      }
    });

    _durationSubscription = _audioPlayer.onDurationChanged.listen((dur) {
      _duration = dur;
      notifyListeners();
    });

    _completionSubscription = _audioPlayer.onPlayerComplete.listen((_) {
      if (_crossfadeInProgress) return;
      unawaited(_handlePlaybackCompleted());
    });
  }

  Future<void> _unbindPlayerStreams() async {
    await _playerStateSubscription?.cancel();
    await _positionSubscription?.cancel();
    await _durationSubscription?.cancel();
    await _completionSubscription?.cancel();
    _playerStateSubscription = null;
    _positionSubscription = null;
    _durationSubscription = null;
    _completionSubscription = null;
  }

  void setCrossfadeEnabled(bool enabled) {
    if (_crossfadeEnabled == enabled) return;
    _crossfadeEnabled = enabled;
    if (!enabled) unawaited(_cancelCrossfade());
    unawaited(_persistPlaybackPreferences());
    notifyListeners();
  }

  void setCrossfadeDuration(Duration duration) {
    const allowedSeconds = [3, 5, 8, 10];
    if (!allowedSeconds.contains(duration.inSeconds)) return;
    _crossfadeDuration = duration;
    unawaited(_persistPlaybackPreferences());
    notifyListeners();
  }

  int? _resolveCrossfadeTargetIndex() {
    if (!_autoPlayNext || _queue.length < 2 || _currentSong == null) return null;
    if (_repeatMode == RepeatMode.one) return null;

    if (_isShuffled) {
      var candidate = _queueIndex;
      while (candidate == _queueIndex) {
        candidate = _random.nextInt(_queue.length);
      }
      return candidate;
    }

    if (_queueIndex < _queue.length - 1) return _queueIndex + 1;
    if (_repeatMode == RepeatMode.all) return 0;
    return null;
  }

  Future<void> _maybeStartCrossfade(Duration position) async {
    if (!_crossfadeEnabled ||
        !_isPlaying ||
        _crossfadeInProgress ||
        _crossfadeFinishing ||
        _currentSong == null ||
        _sleepTimerTrackId == _currentSong!.id ||
        _crossfadeAttemptedForSongId == _currentSong!.id) {
      return;
    }

    final targetIndex = _resolveCrossfadeTargetIndex();
    if (targetIndex == null) return;

    final total = _duration > Duration.zero ? _duration : _currentSong!.duration;
    final remaining = total - position;
    if (remaining <= Duration.zero || remaining > _crossfadeDuration) return;

    final targetSong = _queue[targetIndex];
    if (targetSong.id == _currentSong!.id) return;

    _crossfadeAttemptedForSongId = _currentSong!.id;
    await _beginCrossfade(targetSong, targetIndex, remaining);
  }

  Future<void> _beginCrossfade(
    SongInfo targetSong,
    int targetIndex,
    Duration remaining,
  ) async {
    if (_crossfadeInProgress || _crossfadeFinishing) return;

    final incoming = AudioPlayer();
    _crossfadePlayer = incoming;
    _crossfadeTargetSong = targetSong;
    _crossfadeInProgress = true;
    _crossfadePausedByUser = false;
    _crossfadeTickRunning = false;
    _crossfadeElapsedMs = 0;
    _crossfadeProgress = 0.0;
    _activeCrossfadeDuration = remaining < _crossfadeDuration
        ? remaining
        : _crossfadeDuration;

    try {
      await incoming.setVolume(0.0);
      final source = targetSong.isImported
          ? DeviceFileSource(targetSong.audioPath)
          : AssetSource(targetSong.audioPath);
      await incoming.play(source);
      await incoming.setPlaybackRate(_playbackRate);
      _startCrossfadeTimer();
      notifyListeners();
    } catch (error) {
      debugPrint('CROSSFADE START ERROR: $error');
      await _cancelCrossfade();
    }
  }

  void _startCrossfadeTimer() {
    _crossfadeTimer?.cancel();
    _crossfadeTimer = Timer.periodic(const Duration(milliseconds: 60), (timer) {
      if (_crossfadeTickRunning ||
          _crossfadePausedByUser ||
          !_crossfadeInProgress) {
        return;
      }
      _crossfadeTickRunning = true;
      unawaited(_advanceCrossfade());
    });
  }

  Future<void> _advanceCrossfade() async {
    try {
      final incoming = _crossfadePlayer;
      if (incoming == null || !_crossfadeInProgress) return;

      _crossfadeElapsedMs += 60;
      final totalMs = _activeCrossfadeDuration.inMilliseconds;
      _crossfadeProgress = totalMs <= 0
          ? 1.0
          : (_crossfadeElapsedMs / totalMs).clamp(0.0, 1.0).toDouble();

      // Equal-power curves sound more natural than a straight linear fade.
      final angle = _crossfadeProgress * pi / 2;
      final outgoingGain = cos(angle).clamp(0.0, 1.0).toDouble();
      final incomingGain = sin(angle).clamp(0.0, 1.0).toDouble();
      await _audioPlayer.setVolume(_volume * outgoingGain);
      await incoming.setVolume(_volume * incomingGain);

      if (_crossfadeProgress >= 1.0) {
        _crossfadeTimer?.cancel();
        await _finishCrossfade();
      }
    } catch (error) {
      debugPrint('CROSSFADE UPDATE ERROR: $error');
      await _cancelCrossfade();
    } finally {
      _crossfadeTickRunning = false;
    }
  }

  Future<void> _finishCrossfade() async {
    final incoming = _crossfadePlayer;
    final nextSong = _crossfadeTargetSong;
    if (incoming == null || nextSong == null || _crossfadeFinishing) return;

    _crossfadeFinishing = true;
    _crossfadeTimer?.cancel();
    final outgoing = _audioPlayer;

    try {
      await incoming.setVolume(_volume);
      await _unbindPlayerStreams();

      // Transfer the incoming player to the background media handler before
      // disposing the outgoing player. Lock-screen controls then target the
      // same player that is audible after the transition.
      final backgroundHandler = _backgroundHandler;
      if (backgroundHandler != null) {
        await backgroundHandler.replacePlayer(incoming);
      }
      _audioPlayer = incoming;
      _crossfadePlayer = null;
      _bindPlayerStreams();

      try {
        await outgoing.stop();
      } catch (_) {}
      try {
        await outgoing.dispose();
      } catch (_) {}

      final resolvedIndex = _queue.indexWhere((song) => song.id == nextSong.id);
      if (resolvedIndex >= 0) {
        _queueIndex = resolvedIndex;
      } else {
        _queue.add(nextSong);
        _queueIndex = _queue.length - 1;
      }

      _currentSong = nextSong;
      _position = await incoming.getCurrentPosition() ?? Duration.zero;
      _duration = await incoming.getDuration() ?? nextSong.duration;
      _isPlaying = true;
      _crossfadeInProgress = false;
      _crossfadeTargetSong = null;
      _crossfadeAttemptedForSongId = null;
      _crossfadeProgress = 0.0;

      _backgroundHandler?.setCurrentSong(nextSong);
      _syncBackgroundQueue();
      await _recordListeningHistory(nextSong);
      notifyListeners();
    } catch (error) {
      debugPrint('CROSSFADE FINISH ERROR: $error');
      // Keep the incoming player active when possible; this is preferable to
      // leaving both players silent after a failed hand-off.
      _audioPlayer = incoming;
      _crossfadePlayer = null;
      _crossfadeInProgress = false;
      _isPlaying = true;
      try {
        await incoming.setVolume(_volume);
        await _unbindPlayerStreams();
        _bindPlayerStreams();
      } catch (_) {}
      notifyListeners();
    } finally {
      _crossfadeFinishing = false;
    }
  }

  Future<void> _cancelCrossfade() async {
    if (_crossfadeFinishing) return;
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    final incoming = _crossfadePlayer;
    _crossfadePlayer = null;
    _crossfadeInProgress = false;
    _crossfadeTargetSong = null;
    _crossfadeProgress = 0.0;
    _crossfadePausedByUser = false;
    if (incoming != null) {
      try {
        await incoming.stop();
      } catch (_) {}
      try {
        await incoming.dispose();
      } catch (_) {}
    }
    try {
      await _audioPlayer.setVolume(_volume);
    } catch (_) {}
  }

  Future<void> _recordListeningHistory(SongInfo song) async {
    try {
      await DatabaseHelper.instance.recordListeningHistory(
        songKey: song.id,
        title: song.title,
        artist: song.artist,
        album: song.album,
        genre: song.genre,
        durationMs: song.duration.inMilliseconds,
        isImported: song.isImported,
      );
    } catch (error) {
      debugPrint('LISTENING HISTORY WRITE ERROR: $error');
    }
  }

  Future<void> playSong(SongInfo song) async {
    final index = _queue.indexWhere((item) => item.id == song.id);
    if (index >= 0) {
      _queueIndex = index;
    } else {
      _queue.add(song);
      _queueIndex = _queue.length - 1;
    }
    await _startSong(song);
  }

  Future<void> _startSong(SongInfo song) async {
    await _cancelCrossfade();

    // "End of current song" is tied to the track that was playing when the
    // timer was selected. Starting a different track cancels that timer.
    if (_sleepTimerTrackId != null && _sleepTimerTrackId != song.id) {
      _clearSleepTimer(notify: false);
    }

    _crossfadeAttemptedForSongId = null;
    _currentSong = song;
    _backgroundHandler?.setCurrentSong(song);
    _syncBackgroundQueue();
    _position = Duration.zero;
    _duration = song.duration;
    notifyListeners();

    await _audioPlayer.stop();
    await _audioPlayer.setVolume(_volume);
    if (song.isImported) {
      await _audioPlayer.play(DeviceFileSource(song.audioPath));
    } else {
      await _audioPlayer.play(AssetSource(song.audioPath));
    }

    try {
      await _audioPlayer.setPlaybackRate(_playbackRate);
      await _backgroundHandler?.setPlaybackSpeed(_playbackRate);
    } catch (error) {
      debugPrint('PLAYBACK RATE APPLY ERROR: $error');
    }

    await _recordListeningHistory(song);
    _isPlaying = true;
    notifyListeners();
  }

  Future<void> playPause() async {
    if (_playbackCommandInProgress || _currentSong == null) return;
    await _setPlayingFromRemote(!_isPlaying);
  }

  Future<void> _setPlayingFromRemote(bool shouldPlay) async {
    if (_currentSong == null) return;
    _playbackCommandInProgress = true;
    try {
      final incoming = _crossfadePlayer;
      if (shouldPlay) {
        await _audioPlayer.resume();
        if (_crossfadeInProgress && incoming != null) {
          await incoming.resume();
          _crossfadePausedByUser = false;
        }
      } else {
        if (_crossfadeInProgress && incoming != null) {
          _crossfadePausedByUser = true;
          await incoming.pause();
        }
        await _audioPlayer.pause();
      }
      _isPlaying = shouldPlay;
      notifyListeners();
    } catch (error) {
      debugPrint('Music playback toggle failed: $error');
      rethrow;
    } finally {
      _playbackCommandInProgress = false;
    }
  }

  Future<void> playNext() async {
    if (_queue.isEmpty || _currentSong == null) return;

    if (_isShuffled && _queue.length > 1) {
      var nextIndex = _queueIndex;
      while (nextIndex == _queueIndex) {
        nextIndex = _random.nextInt(_queue.length);
      }
      _queueIndex = nextIndex;
    } else if (_queueIndex < _queue.length - 1) {
      _queueIndex++;
    } else if (_repeatMode == RepeatMode.all) {
      _queueIndex = 0;
    } else {
      await stop();
      return;
    }

    await _startSong(_queue[_queueIndex]);
  }

  Future<void> playPrevious() async {
    if (_currentSong == null || _queue.isEmpty) return;

    if (_position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }

    if (_queueIndex > 0) {
      _queueIndex--;
    } else if (_repeatMode == RepeatMode.all) {
      _queueIndex = _queue.length - 1;
    } else {
      await seek(Duration.zero);
      return;
    }
    await _startSong(_queue[_queueIndex]);
  }

  Future<void> _handlePlaybackCompleted() async {
    if (_crossfadeInProgress || _currentSong == null || _queue.isEmpty) return;

    // Stop exactly when the selected current track finishes, before repeat or
    // queue-advance logic gets a chance to start another song.
    if (_sleepTimerTrackId != null &&
        _sleepTimerTrackId == _currentSong!.id) {
      _clearSleepTimer(notify: false);
      _isPlaying = false;
      _position = _duration;
      notifyListeners();
      return;
    }

    if (_repeatMode == RepeatMode.one) {
      try {
        await _audioPlayer.seek(Duration.zero);
        await _audioPlayer.resume();
        _position = Duration.zero;
        _isPlaying = true;
        notifyListeners();
      } catch (error) {
        debugPrint('Repeat-one playback failed: $error');
      }
      return;
    }

    if (!_autoPlayNext) {
      _isPlaying = false;
      _position = _duration;
      notifyListeners();
      return;
    }

    if (_isShuffled && _queue.length > 1) {
      var nextIndex = _queueIndex;
      while (nextIndex == _queueIndex) {
        nextIndex = _random.nextInt(_queue.length);
      }
      _queueIndex = nextIndex;
      await _startSong(_queue[_queueIndex]);
      return;
    }

    if (_queueIndex < _queue.length - 1) {
      _queueIndex++;
      await _startSong(_queue[_queueIndex]);
    } else if (_repeatMode == RepeatMode.all) {
      _queueIndex = 0;
      await _startSong(_queue[_queueIndex]);
    } else {
      _isPlaying = false;
      _position = _duration;
      notifyListeners();
    }
  }

  void toggleShuffle() {
    _isShuffled = !_isShuffled;
    _syncBackgroundQueue();
    notifyListeners();
  }

  void cycleRepeatMode() {
    switch (_repeatMode) {
      case RepeatMode.off:
        _repeatMode = RepeatMode.all;
        break;
      case RepeatMode.all:
        _repeatMode = RepeatMode.one;
        break;
      case RepeatMode.one:
        _repeatMode = RepeatMode.off;
        break;
    }
    _syncBackgroundQueue();
    unawaited(_persistPlaybackPreferences());
    notifyListeners();
  }

  /// Adds a track to the end of the current playback queue.
  void addToQueue(SongInfo song) {
    _queue.add(song);
    if (_currentSong == null && _queue.length == 1) {
      _queueIndex = 0;
    }
    _syncBackgroundQueue();
    notifyListeners();
  }

  /// Inserts a track immediately after the current track.
  void addNextInQueue(SongInfo song) {
    if (_currentSong == null) {
      _queue.insert(0, song);
      _queueIndex = 0;
    } else {
      final insertAt = (_queueIndex + 1).clamp(0, _queue.length).toInt();
      _queue.insert(insertAt, song);
    }
    _syncBackgroundQueue();
    notifyListeners();
  }

  /// Reorders only upcoming tracks. The currently playing track and playback
  /// position are not changed by this operation.
  void reorderUpcoming(int oldIndex, int newIndex) {
    final start = upcomingQueueStartIndex;
    final count = _queue.length - start;
    if (oldIndex < 0 || oldIndex >= count || newIndex < 0 || newIndex > count) {
      return;
    }

    var targetIndex = newIndex;
    if (targetIndex > oldIndex) targetIndex -= 1;
    if (targetIndex < 0 || targetIndex >= count || targetIndex == oldIndex) {
      return;
    }

    final item = _queue.removeAt(start + oldIndex);
    _queue.insert(start + targetIndex, item);
    _syncBackgroundQueue();
    notifyListeners();
  }

  /// Removes an upcoming queue entry by its absolute queue index.
  void removeQueuedSongAt(int index) {
    final start = upcomingQueueStartIndex;
    if (index < start || index >= _queue.length) return;
    _queue.removeAt(index);
    if (_currentSong == null && _queue.isEmpty) _queueIndex = 0;
    _syncBackgroundQueue();
    notifyListeners();
  }

  /// Removes all tracks after the current song. If nothing is playing, clears
  /// the entire pending queue.
  void clearUpcomingQueue() {
    final start = upcomingQueueStartIndex;
    if (start >= _queue.length) return;
    _queue.removeRange(start, _queue.length);
    _syncBackgroundQueue();
    notifyListeners();
  }

  Future<void> playQueueIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _queueIndex = index;
    await _startSong(_queue[index]);
  }

  Future<void> playQueueSong(SongInfo song) async {
    final index = _queue.indexWhere((item) => item.id == song.id);
    if (index >= 0) {
      await playQueueIndex(index);
    } else {
      _queue.add(song);
      await playQueueIndex(_queue.length - 1);
    }
  }

  Future<void> stop() async {
    // A manual Stop also cancels a pending sleep timer and any overlapping track.
    _clearSleepTimer(notify: false);
    await _cancelCrossfade();
    await _audioPlayer.stop();
    _isPlaying = false;
    _position = Duration.zero;
    notifyListeners();
  }

  Future<void> seek(Duration position) async {
    if (_crossfadeInProgress) {
      await _cancelCrossfade();
      _crossfadeAttemptedForSongId = _currentSong?.id;
    }
    await _audioPlayer.seek(position);
    _position = position;
    notifyListeners();
  }

  Future<void> setVolume(double vol) async {
    _volume = vol.clamp(0.0, 1.0).toDouble();
    final incoming = _crossfadePlayer;
    if (_crossfadeInProgress && incoming != null) {
      final angle = _crossfadeProgress * pi / 2;
      await _audioPlayer.setVolume(_volume * cos(angle));
      await incoming.setVolume(_volume * sin(angle));
    } else {
      await _audioPlayer.setVolume(_volume);
    }
    notifyListeners();
  }

  /// Changes playback speed while keeping the selected value for the next song.
  /// Supported app range: 0.5x to 2.0x.
  Future<bool> setPlaybackRate(double rate) async {
    final safeRate = rate.clamp(0.5, 2.0).toDouble();

    try {
      await _audioPlayer.setPlaybackRate(safeRate);
      final incoming = _crossfadePlayer;
      if (_crossfadeInProgress && incoming != null) {
        await incoming.setPlaybackRate(safeRate);
      }
      _playbackRate = safeRate;
      await _backgroundHandler?.setPlaybackSpeed(safeRate);
      unawaited(_persistPlaybackPreferences());
      notifyListeners();
      return true;
    } catch (error) {
      debugPrint('PLAYBACK RATE CHANGE ERROR: $error');
      return false;
    }
  }

  void togglePause() {
    playPause();
  }

  void startSleepTimer(Duration duration) {
    if (duration <= Duration.zero) return;

    _clearSleepTimer(notify: false);
    _sleepTimerEndsAt = DateTime.now().add(duration);
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      final end = _sleepTimerEndsAt;
      if (end == null) {
        timer.cancel();
        return;
      }

      if (!DateTime.now().isBefore(end)) {
        _clearSleepTimer(notify: false);
        try {
          await _cancelCrossfade();
          await _audioPlayer.stop();
        } catch (error) {
          debugPrint('SLEEP TIMER STOP ERROR: $error');
        }
        _isPlaying = false;
        _position = Duration.zero;
        notifyListeners();
        return;
      }

      // Notify once per second so the remaining-time label stays live.
      notifyListeners();
    });
    notifyListeners();
  }

  void startSleepTimerAtEndOfCurrentSong() {
    if (_currentSong == null) return;
    _clearSleepTimer(notify: false);
    _sleepTimerTrackId = _currentSong!.id;
    notifyListeners();
  }

  void cancelSleepTimer() {
    if (!isSleepTimerActive) return;
    _clearSleepTimer(notify: false);
    notifyListeners();
  }

  void _clearSleepTimer({required bool notify}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerEndsAt = null;
    _sleepTimerTrackId = null;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _crossfadeTimer?.cancel();
    unawaited(_unbindPlayerStreams());
    final incoming = _crossfadePlayer;
    if (incoming != null) {
      unawaited(incoming.stop());
      unawaited(incoming.dispose());
    }
    if (_backgroundHandler == null) {
      unawaited(_audioPlayer.dispose());
    }
    super.dispose();
  }
}
