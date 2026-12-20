import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../music_controller.dart';
import '../song_data.dart';
import '../widgets/song_artwork.dart';
import 'listening_wrapped_screen.dart';

class MusicInsightsScreen extends StatefulWidget {
  const MusicInsightsScreen({super.key});

  @override
  State<MusicInsightsScreen> createState() => _MusicInsightsScreenState();
}

class _MusicInsightsScreenState extends State<MusicInsightsScreen> {
  bool _isLoading = true;
  String? _error;
  int? _selectedDays = 30;

  Map<String, dynamic> _overview = {};
  List<Map<String, dynamic>> _topSongs = [];
  List<Map<String, dynamic>> _topArtists = [];
  List<Map<String, dynamic>> _topGenres = [];
  List<Map<String, dynamic>> _activity = [];
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _dayparts = [];
  List<Map<String, dynamic>> _weekdays = [];
  List<Map<String, dynamic>> _monthlyActivity = [];
  List<Map<String, dynamic>> _hourlyActivity = [];
  List<Map<String, dynamic>> _sourceMix = [];
  Map<String, dynamic> _periodComparison = {};
  List<_DiscoveryPick> _discoveryPicks = [];

  Color get _accent => Theme.of(context).colorScheme.primary;
  Color get _surface => Theme.of(context).colorScheme.surface;
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _muted => _isDark ? Colors.white60 : Colors.black54;

  @override
  void initState() {
    super.initState();
    _loadInsights();
  }

  Future<void> _loadInsights() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final db = DatabaseHelper.instance;
      final controller = context.read<MusicController>();
      final comparisonDays = _selectedDays ?? 30;
      final results = await Future.wait<dynamic>([
        db.getListeningInsightsOverview(days: _selectedDays),
        db.getTopListeningSongs(days: _selectedDays, limit: 5),
        db.getTopListeningArtists(days: _selectedDays, limit: 5),
        db.getTopListeningGenres(days: _selectedDays, limit: 5),
        db.getListeningActivity(days: 7),
        db.getListeningHistoryEntries(limit: 10),
        db.getListeningDaypartPattern(days: comparisonDays),
        db.getListeningWeekdayPattern(days: comparisonDays),
        db.getListeningPeriodComparison(days: comparisonDays),
        db.getListeningDiscoverySignals(),
        db.getListeningMonthlyActivity(months: 6),
        db.getListeningHourlyPattern(days: _selectedDays),
        db.getListeningSourceMix(days: _selectedDays),
      ]);

      final topGenres = List<Map<String, dynamic>>.from(results[3] as List);
      final topArtists = List<Map<String, dynamic>>.from(results[2] as List);
      final signals = List<Map<String, dynamic>>.from(results[9] as List);
      final recommendations = _rankDiscoveryPicks(
        songs: controller.allSongs,
        likedSongKeys: controller.likedSongs.map((song) => song.id).toSet(),
        signals: signals,
        preferredGenres: topGenres,
        preferredArtists: topArtists,
      );

      if (!mounted) return;
      setState(() {
        _overview = Map<String, dynamic>.from(results[0] as Map);
        _topSongs = List<Map<String, dynamic>>.from(results[1] as List);
        _topArtists = topArtists;
        _topGenres = topGenres;
        _activity = List<Map<String, dynamic>>.from(results[4] as List);
        _history = List<Map<String, dynamic>>.from(results[5] as List);
        _dayparts = List<Map<String, dynamic>>.from(results[6] as List);
        _weekdays = List<Map<String, dynamic>>.from(results[7] as List);
        _periodComparison = Map<String, dynamic>.from(results[8] as Map);
        _monthlyActivity = List<Map<String, dynamic>>.from(results[10] as List);
        _hourlyActivity = List<Map<String, dynamic>>.from(results[11] as List);
        _sourceMix = List<Map<String, dynamic>>.from(results[12] as List);
        _discoveryPicks = recommendations;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  int _number(dynamic value) =>
      value is int ? value : int.tryParse('$value') ?? 0;

  List<_DiscoveryPick> _rankDiscoveryPicks({
    required List<SongInfo> songs,
    required Set<String> likedSongKeys,
    required List<Map<String, dynamic>> signals,
    required List<Map<String, dynamic>> preferredGenres,
    required List<Map<String, dynamic>> preferredArtists,
  }) {
    final signalByKey = <String, Map<String, dynamic>>{
      for (final row in signals)
        if (row['song_key'] != null) row['song_key'].toString(): row,
    };
    final genreRanks = <String, int>{};
    for (var i = 0; i < preferredGenres.length; i++) {
      final genre = preferredGenres[i]['genre']?.toString().trim().toLowerCase() ?? '';
      if (genre.isNotEmpty && genre != 'unknown') genreRanks[genre] = 5 - i;
    }
    final artistRanks = <String, int>{};
    for (var i = 0; i < preferredArtists.length; i++) {
      final artist = preferredArtists[i]['artist']?.toString().trim().toLowerCase() ?? '';
      if (artist.isNotEmpty) artistRanks[artist] = 5 - i;
    }

    final picks = <_DiscoveryPick>[];
    for (final song in songs) {
      if (likedSongKeys.contains(song.id)) continue;
      final signal = signalByKey[song.id];
      final playCount = _number(signal?['play_count']);
      final genreKey = song.genre.trim().toLowerCase();
      final artistKey = song.artist.trim().toLowerCase();
      final genreRank = genreRanks[genreKey] ?? 0;
      final artistRank = artistRanks[artistKey] ?? 0;
      final lastPlayed = DateTime.tryParse(signal?['last_played']?.toString() ?? '');
      final daysSincePlay = lastPlayed == null
          ? null
          : DateTime.now().difference(lastPlayed).inDays.clamp(0, 3650);

      var score = 0.0;
      if (signal == null) score += 12;
      score += genreRank * 2.0;
      score += artistRank * 1.5;
      score += (5 - playCount.clamp(0, 5)).toDouble() * 0.8;
      if (daysSincePlay != null) {
        score += (daysSincePlay / 15).clamp(0, 4).toDouble();
      }
      if (genreKey.isNotEmpty) score += 0.5;

      final reason = signal == null
          ? 'A fresh pick from your library'
          : genreRank > 0
              ? 'Matches your interest in ${song.genre}'
              : artistRank > 0
                  ? 'From an artist you enjoy'
                  : daysSincePlay != null && daysSincePlay >= 21
                      ? 'Ready for a revisit'
                      : 'A less-played track in your library';
      picks.add(_DiscoveryPick(song, reason, score));
    }

    picks.sort((a, b) {
      final scoreOrder = b.score.compareTo(a.score);
      return scoreOrder != 0 ? scoreOrder : a.song.title.toLowerCase().compareTo(b.song.title.toLowerCase());
    });

    // If every available song is liked, still offer useful suggestions rather
    // than showing an empty panel; the least recently played liked tracks are
    // selected from the same profile's local catalogue.
    if (picks.isEmpty) {
      for (final song in songs) {
        final signal = signalByKey[song.id];
        final lastPlayed = DateTime.tryParse(signal?['last_played']?.toString() ?? '');
        final daysSincePlay = lastPlayed == null
            ? null
            : DateTime.now().difference(lastPlayed).inDays.clamp(0, 3650);
        final score = (daysSincePlay ?? 365) + (5 - _number(signal?['play_count']).clamp(0, 5));
        picks.add(_DiscoveryPick(song, 'One of your liked tracks to revisit', score.toDouble()));
      }
      picks.sort((a, b) => b.score.compareTo(a.score));
    }

    return picks.take(6).toList(growable: false);
  }

  String _formatListeningTime(int milliseconds) {
    final totalMinutes = (milliseconds / 60000).round();
    if (totalMinutes < 60) return '${totalMinutes}m';
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours < 24) {
      return minutes == 0 ? '${hours}h' : '${hours}h ${minutes}m';
    }
    final days = hours ~/ 24;
    final remainingHours = hours % 24;
    return remainingHours == 0 ? '${days}d' : '${days}d ${remainingHours}h';
  }

  String _two(int value) => value.toString().padLeft(2, '0');

  String _formatDate(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return 'Recently';
    final local = date.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    if (day == today) return 'Today, ${_two(local.hour)}:${_two(local.minute)}';
    if (day == today.subtract(const Duration(days: 1))) {
      return 'Yesterday, ${_two(local.hour)}:${_two(local.minute)}';
    }
    return '${local.day}/${local.month}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final textColor = _isDark ? Colors.white : const Color(0xFF171821);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Music Insights',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Your Music Wrapped',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ListeningWrappedScreen(),
                ),
              );
            },
            icon: const Icon(Icons.auto_awesome_rounded),
          ),
          IconButton(
            tooltip: 'Refresh insights',
            onPressed: _loadInsights,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError(textColor)
              : RefreshIndicator(
                  onRefresh: _loadInsights,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                    children: [
                      _buildHero(),
                      const SizedBox(height: 18),
                      _buildPeriodSelector(),
                      const SizedBox(height: 16),
                      _buildOverviewGrid(),
                      const SizedBox(height: 24),
                      _sectionTitle('Your listening activity', 'Last 7 days'),
                      const SizedBox(height: 10),
                      _buildActivityChart(),
                      const SizedBox(height: 24),
                      _sectionTitle('Six-month listening trend', 'Monthly play starts'),
                      const SizedBox(height: 10),
                      _buildMonthlyTrend(),
                      const SizedBox(height: 24),
                      _sectionTitle('Your listening hours', _selectedDays == null ? 'All time' : 'Selected period'),
                      const SizedBox(height: 10),
                      _buildHourlyHeatmap(),
                      const SizedBox(height: 24),
                      _sectionTitle('Music source mix', _selectedDays == null ? 'All time' : 'Selected period'),
                      const SizedBox(height: 10),
                      _buildSourceMix(),
                      const SizedBox(height: 24),
                      _sectionTitle('Listening momentum', _selectedDays == null ? 'Last 30 vs previous 30 days' : 'Compared with previous period'),
                      const SizedBox(height: 10),
                      _buildTrendComparison(),
                      const SizedBox(height: 24),
                      _sectionTitle('Your listening rhythm', 'Time of day & weekday'),
                      const SizedBox(height: 10),
                      _buildListeningRhythm(),
                      const SizedBox(height: 24),
                      _sectionTitle('Picked for you', 'Local music discovery'),
                      const SizedBox(height: 10),
                      _buildDiscoveryPicks(),
                      const SizedBox(height: 24),
                      _sectionTitle('Most played songs', 'Top 5'),
                      const SizedBox(height: 10),
                      _buildTopSongs(),
                      const SizedBox(height: 24),
                      _sectionTitle('Most played artists', 'Top 5'),
                      const SizedBox(height: 10),
                      _buildTopArtists(),
                      const SizedBox(height: 24),
                      _sectionTitle('Your top genres', 'By play count'),
                      const SizedBox(height: 10),
                      _buildTopGenres(),
                      const SizedBox(height: 24),
                      _sectionTitle('Recently played', 'Latest 10'),
                      const SizedBox(height: 10),
                      _buildRecentHistory(),
                      const SizedBox(height: 16),
                      _buildDataNote(),
                    ],
                  ),
                ),
    );
  }

  Widget _buildError(Color textColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.insights_rounded,
              size: 42,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 12),
            Text(
              'Unable to load music insights',
              style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Unknown error',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadInsights,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHero() {
    final plays = _number(_overview['total_plays']);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _accent.withValues(alpha: 0.95),
            const Color(0xFF5826A8),
            const Color(0xFF21132F),
          ],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'YOUR SOUND, YOUR STORY',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  plays == 0 ? 'Your music journey starts here.' : '$plays recorded plays',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _selectedDays == null
                      ? 'Across all your listening history'
                      : 'Based on the last ${_selectedDays!} days',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Icon(Icons.graphic_eq_rounded, size: 54, color: Colors.white),
        ],
      ),
    );
  }

  Widget _buildPeriodSelector() {
    const options = <({String label, int? days})>[
      (label: '7 days', days: 7),
      (label: '30 days', days: 30),
      (label: '90 days', days: 90),
      (label: 'All time', days: null),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final selected = _selectedDays == option.days;
        return ChoiceChip(
          label: Text(option.label),
          selected: selected,
          onSelected: (_) {
            if (_selectedDays == option.days) return;
            setState(() => _selectedDays = option.days);
            _loadInsights();
          },
          selectedColor: _accent.withValues(alpha: 0.2),
          labelStyle: TextStyle(
            color: selected ? _accent : _muted,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
          side: BorderSide(
            color: selected
                ? _accent.withValues(alpha: 0.55)
                : _muted.withValues(alpha: 0.2),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildOverviewGrid() {
    final items = [
      _InsightMetric(
        'Total plays',
        '${_number(_overview['total_plays'])}',
        Icons.play_circle_fill_rounded,
      ),
      _InsightMetric(
        'Unique songs',
        '${_number(_overview['unique_songs'])}',
        Icons.music_note_rounded,
      ),
      _InsightMetric(
        'Artists',
        '${_number(_overview['unique_artists'])}',
        Icons.person_rounded,
      ),
      _InsightMetric(
        'Est. listening',
        _formatListeningTime(_number(_overview['estimated_listening_ms'])),
        Icons.schedule_rounded,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        // Keep the summary cards compact on wide desktop windows.
        // A fixed extent avoids cards growing to 400+ px tall when the
        // available width is large.
        mainAxisExtent: 108,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: _muted.withValues(alpha: 0.12)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: _accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item.value,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
        ),
        Text(
          subtitle,
          style: TextStyle(
            color: _muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildActivityChart() {
    final byDate = <String, int>{};
    for (final row in _activity) {
      byDate[row['play_date']?.toString() ?? ''] = _number(row['play_count']);
    }

    final now = DateTime.now();
    final days = List.generate(7, (index) {
      final date = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: 6 - index));
      final key = '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}-${_two(date.day)}';
      return (date: date, count: byDate[key] ?? 0);
    });
    final maxCount = days.fold<int>(
      1,
      (value, item) => item.count > value ? item.count : value,
    );
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _muted.withValues(alpha: 0.12)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Play starts per day', style: TextStyle(color: _muted, fontSize: 11)),
              Text(
                '${days.fold<int>(0, (sum, item) => sum + item.count)} total',
                style: TextStyle(color: _accent, fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            // Extra vertical room prevents a small RenderFlex overflow
            // when the OS text scale or font metrics differ.
            height: 124,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: days.map((item) {
                final barHeight = item.count == 0
                    ? 4.0
                    : (item.count / maxCount * 76).clamp(8.0, 76.0).toDouble();
                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '${item.count}',
                        style: TextStyle(color: _muted, fontSize: 9, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        height: barHeight,
                        width: 18,
                        decoration: BoxDecoration(
                          color: item.count == 0
                              ? _muted.withValues(alpha: 0.18)
                              : _accent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        weekdays[item.date.weekday - 1],
                        style: TextStyle(color: _muted, fontSize: 10, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyTrend() {
    final now = DateTime.now();
    final monthKeys = List.generate(6, (index) {
      final date = DateTime(now.year, now.month - (5 - index), 1);
      return '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}';
    });
    final counts = <String, int>{
      for (final row in _monthlyActivity)
        row['month_key']?.toString() ?? '': _number(row['play_count']),
    };
    final points = monthKeys.map((key) => counts[key] ?? 0).toList();
    final maxCount = points.fold<int>(1, (a, b) => a > b ? a : b);
    final total = points.fold<int>(0, (a, b) => a + b);
    final labels = monthKeys.map((key) {
      final parts = key.split('-');
      final month = int.tryParse(parts.last) ?? 1;
      const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return names[(month - 1).clamp(0, 11).toInt()];
    }).toList();

    return _sectionCard(
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$total play starts in the last 6 months',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
                Text('Monthly', style: TextStyle(color: _muted, fontSize: 10)),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 132,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(points.length, (index) {
                  final count = points[index];
                  final barHeight = count == 0
                      ? 4.0
                      : (count / maxCount * 82).clamp(8.0, 82.0).toDouble();
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('$count', style: TextStyle(color: _muted, fontSize: 9, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 5),
                          Container(
                            height: barHeight,
                            width: 22,
                            decoration: BoxDecoration(
                              color: count == 0 ? _muted.withValues(alpha: 0.16) : _accent.withValues(alpha: 0.82),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(labels[index], style: TextStyle(color: _muted, fontSize: 9, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
            if (total == 0) ...[
              const SizedBox(height: 6),
              Text('Monthly activity will appear after you play music.', style: TextStyle(color: _muted, fontSize: 10)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHourlyHeatmap() {
    final counts = <int, int>{
      for (final row in _hourlyActivity)
        _number(row['hour_of_day']): _number(row['play_count']),
    };
    final maxCount = counts.values.fold<int>(0, (a, b) => a > b ? a : b);
    final total = counts.values.fold<int>(0, (a, b) => a + b);

    return _sectionCard(
      Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              total == 0 ? 'Your hourly listening pattern will appear here.' : '$total recorded plays across the day',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 24,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 6,
                crossAxisSpacing: 7,
                mainAxisSpacing: 7,
                childAspectRatio: 1.45,
              ),
              itemBuilder: (context, index) {
                final count = counts[index] ?? 0;
                final intensity = maxCount == 0 ? 0.0 : count / maxCount;
                final label = index.toString().padLeft(2, '0');
                return Tooltip(
                  message: '$label:00 · $count plays',
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: count == 0 ? 0.07 : 0.15 + intensity * 0.72),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _muted.withValues(alpha: 0.10)),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: count == 0 ? _muted : Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 9),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('12 AM', style: TextStyle(color: _muted, fontSize: 9)),
                Text('6 AM', style: TextStyle(color: _muted, fontSize: 9)),
                Text('12 PM', style: TextStyle(color: _muted, fontSize: 9)),
                Text('6 PM', style: TextStyle(color: _muted, fontSize: 9)),
                Text('11 PM', style: TextStyle(color: _muted, fontSize: 9)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceMix() {
    var imported = 0;
    var builtIn = 0;
    for (final row in _sourceMix) {
      final count = _number(row['play_count']);
      if (row['source']?.toString() == 'Imported') {
        imported = count;
      } else {
        builtIn = count;
      }
    }
    final total = imported + builtIn;
    final importedShare = total == 0 ? 0.0 : imported / total;
    final builtInShare = total == 0 ? 0.0 : builtIn / total;

    return _sectionCard(
      Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              total == 0 ? 'Play music to see which collection you use most.' : '$total recorded plays by music source',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 13),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 12,
                child: Row(
                  children: [
                    if (imported > 0)
                      Expanded(flex: imported, child: Container(color: _accent)),
                    if (builtIn > 0)
                      Expanded(flex: builtIn, child: Container(color: const Color(0xFF8B6BD6))),
                    if (total == 0)
                      Expanded(child: Container(color: _muted.withValues(alpha: 0.15))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _sourceLegend('Imported', imported, importedShare, _accent)),
                const SizedBox(width: 12),
                Expanded(child: _sourceLegend('Built-in / shared', builtIn, builtInShare, const Color(0xFF8B6BD6))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sourceLegend(String label, int count, double share, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 9,
          height: 9,
          margin: const EdgeInsets.only(top: 3),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _muted, fontSize: 10)),
              const SizedBox(height: 3),
              Text('$count · ${(share * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTrendComparison() {
    final current = _number(_periodComparison['current_plays']);
    final previous = _number(_periodComparison['previous_plays']);
    final difference = current - previous;
    final percentage = previous == 0
        ? (current == 0 ? 0 : 100)
        : ((difference / previous) * 100).round();
    final isUp = difference > 0;
    final isDown = difference < 0;
    final trendColor = isUp
        ? const Color(0xFF39C98A)
        : isDown
            ? const Color(0xFFFF8A80)
            : _muted;
    final label = previous == 0 && current > 0
        ? 'New activity'
        : isUp
            ? '+$percentage%'
            : isDown
                ? '$percentage%'
                : 'No change';

    return _sectionCard(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 440;
            final metrics = [
              _TrendMetric('This period', current.toString(), Icons.play_circle_outline_rounded),
              _TrendMetric('Previous period', previous.toString(), Icons.history_rounded),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(color: trendColor, fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                    ),
                    Text(
                      difference == 0 ? 'Plays are steady' : '${difference > 0 ? '+' : ''}$difference plays',
                      style: TextStyle(color: _muted, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (compact)
                  Column(
                    children: metrics.map((metric) => _buildTrendMetric(metric)).toList(),
                  )
                else
                  Row(
                    children: [
                      Expanded(child: _buildTrendMetric(metrics[0])),
                      const SizedBox(width: 10),
                      Expanded(child: _buildTrendMetric(metrics[1])),
                    ],
                  ),
                const SizedBox(height: 8),
                Text(
                  'Comparison uses two consecutive periods of equal length for this profile.',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTrendMetric(_TrendMetric metric) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(metric.icon, color: _accent, size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Text(metric.label, style: TextStyle(color: _muted, fontSize: 11)),
          ),
          Text(metric.value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildListeningRhythm() {
    const daypartOrder = ['Morning', 'Afternoon', 'Evening', 'Night'];
    const daypartIcons = {
      'Morning': Icons.wb_sunny_outlined,
      'Afternoon': Icons.light_mode_outlined,
      'Evening': Icons.wb_twilight_rounded,
      'Night': Icons.nightlight_round,
    };
    final daypartCounts = <String, int>{
      for (final row in _dayparts) row['daypart'].toString(): _number(row['play_count']),
    };
    final maxPart = daypartCounts.values.fold<int>(1, (a, b) => a > b ? a : b);
    const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final weekdayCounts = <int, int>{
      for (final row in _weekdays) _number(row['weekday_index']): _number(row['play_count']),
    };
    final maxDay = weekdayCounts.values.fold<int>(1, (a, b) => a > b ? a : b);
    final peakDayIndex = weekdayCounts.entries.isEmpty
        ? -1
        : weekdayCounts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final peakDaypart = daypartOrder.reduce(
      (a, b) => (daypartCounts[a] ?? 0) >= (daypartCounts[b] ?? 0) ? a : b,
    );
    final total = daypartCounts.values.fold<int>(0, (a, b) => a + b);

    return _sectionCard(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    total == 0 ? 'Your listening pattern will appear here.' : 'You listen most in the ${peakDaypart.toLowerCase()}.',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
                if (peakDayIndex >= 0)
                  Text('Peak day: ${weekdays[peakDayIndex]}', style: TextStyle(color: _accent, fontSize: 10, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 12),
            ...daypartOrder.map((part) {
              final count = daypartCounts[part] ?? 0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 94,
                      child: Row(
                        children: [
                          Icon(daypartIcons[part], size: 15, color: _accent),
                          const SizedBox(width: 7),
                          Expanded(child: Text(part, style: TextStyle(color: _muted, fontSize: 11))),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: count / maxPart,
                          minHeight: 7,
                          backgroundColor: _muted.withValues(alpha: 0.12),
                          color: _accent,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 34,
                      child: Text('$count', textAlign: TextAlign.end, style: TextStyle(color: _muted, fontSize: 10, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 12),
            Row(
              children: List.generate(7, (index) {
                final count = weekdayCounts[index] ?? 0;
                final active = peakDayIndex == index;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      children: [
                        Container(
                          height: 42,
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 13,
                            height: count == 0 ? 3 : (count / maxDay * 38).clamp(4.0, 38.0).toDouble(),
                            decoration: BoxDecoration(
                              color: active ? _accent : _accent.withValues(alpha: count == 0 ? 0.12 : 0.55),
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(weekdays[index], style: TextStyle(color: active ? _accent : _muted, fontSize: 9, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscoveryPicks() {
    if (_discoveryPicks.isEmpty) {
      return _emptyCard('Add or import more songs to get personal discovery picks.');
    }

    final controller = context.read<MusicController>();
    return _sectionCard(
      Column(
        children: _discoveryPicks.map((pick) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SongArtwork(song: pick.song, width: 48, height: 48),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      try {
                        await controller.playSong(pick.song);
                      } catch (error) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Could not play this song: $error')),
                        );
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(pick.song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text(pick.song.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _muted, fontSize: 10)),
                          const SizedBox(height: 3),
                          Text(pick.reason, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _accent, fontSize: 9, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Add to queue',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    controller.addToQueue(pick.song);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${pick.song.title} added to queue')),
                    );
                  },
                  icon: Icon(Icons.queue_music_rounded, color: _accent),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTopSongs() {
    if (_topSongs.isEmpty) {
      return _emptyCard('Play some music to discover your top songs.');
    }
    final maxPlays = _topSongs.fold<int>(
      1,
      (value, row) => _number(row['play_count']) > value
          ? _number(row['play_count'])
          : value,
    );

    return _sectionCard(
      Column(
        children: _topSongs.asMap().entries.map((entry) {
          final index = entry.key;
          final row = entry.value;
          final count = _number(row['play_count']);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 25,
                  child: Text(
                    '${index + 1}'.padLeft(2, '0'),
                    style: TextStyle(color: _accent, fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row['title']?.toString() ?? 'Unknown song',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        row['artist']?.toString() ?? 'Unknown artist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: count / maxPlays,
                          minHeight: 4,
                          backgroundColor: _muted.withValues(alpha: 0.12),
                          color: _accent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '$count plays',
                  style: TextStyle(color: _muted, fontSize: 10, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTopArtists() {
    if (_topArtists.isEmpty) {
      return _emptyCard('Your most-played artists will appear here.');
    }
    return _sectionCard(
      Column(
        children: _topArtists.map((row) {
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: _accent.withValues(alpha: 0.14),
              child: Icon(Icons.person_rounded, color: _accent),
            ),
            title: Text(
              row['artist']?.toString() ?? 'Unknown artist',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            subtitle: Text(
              '${_number(row['unique_songs'])} unique songs',
              style: TextStyle(color: _muted, fontSize: 11),
            ),
            trailing: Text(
              '${_number(row['play_count'])} plays',
              style: TextStyle(color: _accent, fontSize: 11, fontWeight: FontWeight.w800),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTopGenres() {
    if (_topGenres.isEmpty) {
      return _emptyCard('Genre insights will appear as you listen to music.');
    }
    final maxPlays = _topGenres.fold<int>(
      1,
      (value, row) => _number(row['play_count']) > value
          ? _number(row['play_count'])
          : value,
    );
    return _sectionCard(
      Column(
        children: _topGenres.map((row) {
          final count = _number(row['play_count']);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        row['genre']?.toString() ?? 'Unknown',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text('$count plays', style: TextStyle(color: _muted, fontSize: 10)),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: count / maxPlays,
                    minHeight: 7,
                    backgroundColor: _muted.withValues(alpha: 0.12),
                    color: _accent,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRecentHistory() {
    if (_history.isEmpty) {
      return _emptyCard('Your recent listening history will appear here.');
    }
    return _sectionCard(
      Column(
        children: _history.map((row) {
          return ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _accent.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.music_note_rounded, color: _accent, size: 20),
            ),
            title: Text(
              row['title']?.toString() ?? 'Unknown song',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              row['artist']?.toString() ?? 'Unknown artist',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _muted, fontSize: 10),
            ),
            trailing: Text(
              _formatDate(row['played_at']),
              style: TextStyle(color: _muted, fontSize: 9),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _sectionCard(Widget child) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _muted.withValues(alpha: 0.12)),
      ),
      child: child,
    );
  }

  Widget _emptyCard(String message) {
    return _sectionCard(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 8),
        child: Row(
          children: [
            Icon(Icons.music_off_rounded, color: _muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: TextStyle(color: _muted, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDataNote() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: _accent, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'A play is recorded when a song starts. Estimated listening time uses the full track duration for each recorded play; it is not a measurement of the exact time you listened.',
              style: TextStyle(color: _muted, fontSize: 10, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightMetric {
  final String label;
  final String value;
  final IconData icon;

  const _InsightMetric(this.label, this.value, this.icon);
}


class _DiscoveryPick {
  final SongInfo song;
  final String reason;
  final double score;

  const _DiscoveryPick(this.song, this.reason, this.score);
}

class _TrendMetric {
  final String label;
  final String value;
  final IconData icon;

  const _TrendMetric(this.label, this.value, this.icon);
}
