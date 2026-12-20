import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../database/database_helper.dart';

/// Profile-scoped listening recap built from the existing listening_history data.
class ListeningWrappedScreen extends StatefulWidget {
  const ListeningWrappedScreen({super.key});

  @override
  State<ListeningWrappedScreen> createState() => _ListeningWrappedScreenState();
}

class _ListeningWrappedScreenState extends State<ListeningWrappedScreen> {
  bool _loading = true;
  String? _error;
  int? _days = 365;

  Map<String, dynamic> _overview = {};
  List<Map<String, dynamic>> _songs = [];
  List<Map<String, dynamic>> _artists = [];
  List<Map<String, dynamic>> _genres = [];
  List<Map<String, dynamic>> _dayparts = [];
  List<Map<String, dynamic>> _weekdays = [];

  Color get _accent => Theme.of(context).colorScheme.primary;
  Color get _surface => Theme.of(context).colorScheme.surface;
  Color get _muted => Theme.of(context).brightness == Brightness.dark
      ? Colors.white60
      : Colors.black54;

  @override
  void initState() {
    super.initState();
    _loadRecap();
  }

  Future<void> _loadRecap() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final db = DatabaseHelper.instance;
      final rangeDays = _days;
      final patternDays = rangeDays ?? 365;
      final results = await Future.wait<dynamic>([
        db.getListeningInsightsOverview(days: rangeDays),
        db.getTopListeningSongs(days: rangeDays, limit: 5),
        db.getTopListeningArtists(days: rangeDays, limit: 5),
        db.getTopListeningGenres(days: rangeDays, limit: 5),
        db.getListeningDaypartPattern(days: patternDays),
        db.getListeningWeekdayPattern(days: patternDays),
      ]);

      if (!mounted) return;
      setState(() {
        _overview = Map<String, dynamic>.from(results[0] as Map);
        _songs = List<Map<String, dynamic>>.from(results[1] as List);
        _artists = List<Map<String, dynamic>>.from(results[2] as List);
        _genres = List<Map<String, dynamic>>.from(results[3] as List);
        _dayparts = List<Map<String, dynamic>>.from(results[4] as List);
        _weekdays = List<Map<String, dynamic>>.from(results[5] as List);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  int _intValue(dynamic value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

  String _listeningTime(int milliseconds) {
    final minutes = (milliseconds / 60000).round();
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    if (hours < 24) return remaining == 0 ? '${hours}h' : '${hours}h ${remaining}m';
    final days = hours ~/ 24;
    final remainingHours = hours % 24;
    return remainingHours == 0 ? '${days}d' : '${days}d ${remainingHours}h';
  }

  String get _rangeLabel => _days == null ? 'All recorded time' : 'Past 12 months';

  String get _topDaypart {
    if (_dayparts.isEmpty) return 'Not enough listening data yet';
    final sorted = [..._dayparts]
      ..sort((a, b) => _intValue(b['play_count']).compareTo(_intValue(a['play_count'])));
    return sorted.first['daypart']?.toString() ?? 'Not available';
  }

  String get _topWeekday {
    if (_weekdays.isEmpty) return 'Not enough listening data yet';
    const names = <int, String>{
      0: 'Sunday',
      1: 'Monday',
      2: 'Tuesday',
      3: 'Wednesday',
      4: 'Thursday',
      5: 'Friday',
      6: 'Saturday',
    };
    final sorted = [..._weekdays]
      ..sort((a, b) => _intValue(b['play_count']).compareTo(_intValue(a['play_count'])));
    final index = _intValue(sorted.first['weekday_index']);
    return names[index] ?? 'Not available';
  }

  String _recapText() {
    final totalPlays = _intValue(_overview['total_plays']);
    final uniqueSongs = _intValue(_overview['unique_songs']);
    final time = _listeningTime(_intValue(_overview['estimated_listening_ms']));
    final topSong = _songs.isEmpty ? 'No top song recorded' : '${_songs.first['title']} — ${_songs.first['artist']}';
    final topArtist = _artists.isEmpty ? 'No top artist recorded' : _artists.first['artist']?.toString() ?? 'Unknown artist';
    final topGenre = _genres.isEmpty ? 'Not available' : _genres.first['genre']?.toString() ?? 'Unknown';
    return [
      'Zing Music Wrapped',
      _rangeLabel,
      'Recorded plays: $totalPlays',
      'Unique songs: $uniqueSongs',
      'Estimated listening time: $time',
      'Top song: $topSong',
      'Top artist: $topArtist',
      'Top genre: $topGenre',
      if (_days != null) 'Peak listening time: $_topDaypart',
      if (_days != null) 'Most active day: $_topWeekday',
    ].join('\n');
  }

  Future<void> _copyRecap() async {
    await Clipboard.setData(ClipboardData(text: _recapText()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your Wrapped summary was copied.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your Music Wrapped', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Refresh recap',
            onPressed: _loadRecap,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : RefreshIndicator(
                  onRefresh: _loadRecap,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                    children: [
                      _buildHero(),
                      const SizedBox(height: 14),
                      _buildRangeSelector(),
                      const SizedBox(height: 18),
                      _buildSummaryGrid(),
                      const SizedBox(height: 22),
                      _buildTopSong(),
                      const SizedBox(height: 18),
                      _buildRankedSection(
                        title: 'Your top artists',
                        subtitle: 'The artists you played most',
                        rows: _artists,
                        nameKey: 'artist',
                        icon: Icons.person_rounded,
                      ),
                      const SizedBox(height: 18),
                      _buildRankedSection(
                        title: 'Your top tracks',
                        subtitle: 'Your most-played songs',
                        rows: _songs,
                        nameKey: 'title',
                        detailKey: 'artist',
                        icon: Icons.music_note_rounded,
                      ),
                      const SizedBox(height: 18),
                      _buildGenreAndRhythm(),
                      const SizedBox(height: 20),
                      _buildCopyButton(),
                      const SizedBox(height: 14),
                      _buildAccuracyNote(),
                    ],
                  ),
                ),
    );
  }

  Widget _buildHero() {
    final plays = _intValue(_overview['total_plays']);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _accent,
            const Color(0xFF7436C9),
            const Color(0xFF21112F),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text(
                'ZING MUSIC RECAP',
                style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            plays == 0 ? 'Your story starts\nwith the next song.' : 'Your music.\nYour moments.',
            style: const TextStyle(color: Colors.white, fontSize: 30, height: 1.05, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Text(
            '$plays recorded plays • $_rangeLabel',
            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: Icon(Icons.graphic_eq_rounded, color: Colors.white.withValues(alpha: 0.85), size: 46),
          ),
        ],
      ),
    );
  }

  Widget _buildRangeSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _rangeChip('Past 12 months', 365),
        _rangeChip('All time', null),
      ],
    );
  }

  Widget _rangeChip(String label, int? days) {
    final selected = _days == days;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        if (_days == days) return;
        setState(() => _days = days);
        _loadRecap();
      },
      selectedColor: _accent.withValues(alpha: 0.18),
      labelStyle: TextStyle(color: selected ? _accent : _muted, fontWeight: FontWeight.w700, fontSize: 12),
      side: BorderSide(color: selected ? _accent.withValues(alpha: 0.5) : _muted.withValues(alpha: 0.2)),
    );
  }

  Widget _buildSummaryGrid() {
    final metrics = <({String label, String value, IconData icon})>[
      (label: 'Recorded plays', value: '${_intValue(_overview['total_plays'])}', icon: Icons.play_circle_fill_rounded),
      (label: 'Unique tracks', value: '${_intValue(_overview['unique_songs'])}', icon: Icons.library_music_rounded),
      (label: 'Artists', value: '${_intValue(_overview['unique_artists'])}', icon: Icons.people_alt_rounded),
      (label: 'Est. listening', value: _listeningTime(_intValue(_overview['estimated_listening_ms'])), icon: Icons.schedule_rounded),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: metrics.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 100,
          ),
          itemBuilder: (context, index) {
            final metric = metrics[index];
            return Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _muted.withValues(alpha: 0.12)),
              ),
              child: Row(
                children: [
                  Icon(metric.icon, color: _accent, size: 25),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(metric.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _muted, fontSize: 10)),
                        const SizedBox(height: 5),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(metric.value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTopSong() {
    if (_songs.isEmpty) {
      return _emptyCard('Play a few songs to create your top-track moment.');
    }
    final song = _songs.first;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: [_accent.withValues(alpha: 0.22), _surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: _accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('YOUR MOST-PLAYED TRACK', style: TextStyle(color: _accent, fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(color: _accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(15)),
                child: Icon(Icons.album_rounded, color: _accent, size: 30),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song['title']?.toString() ?? 'Unknown title', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text(song['artist']?.toString() ?? 'Unknown artist', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _muted, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text('${_intValue(song['play_count'])} plays', style: TextStyle(color: _accent, fontSize: 12, fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRankedSection({
    required String title,
    required String subtitle,
    required List<Map<String, dynamic>> rows,
    required String nameKey,
    String? detailKey,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 3),
        Text(subtitle, style: TextStyle(color: _muted, fontSize: 11)),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          _emptyCard('No listening records for this section yet.')
        else
          Container(
            decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: _muted.withValues(alpha: 0.12))),
            child: Column(
              children: List.generate(rows.length, (index) {
                final row = rows[index];
                final name = row[nameKey]?.toString().trim();
                final detail = detailKey == null ? null : row[detailKey]?.toString();
                final count = _intValue(row['play_count']);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: _accent.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(9)),
                        child: Text('${index + 1}', style: TextStyle(color: _accent, fontWeight: FontWeight.w900, fontSize: 12)),
                      ),
                      const SizedBox(width: 11),
                      Icon(icon, color: _muted, size: 19),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name == null || name.isEmpty ? 'Unknown' : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                            if (detail != null) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _muted, fontSize: 11)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('$count', style: TextStyle(color: _accent, fontWeight: FontWeight.w900, fontSize: 12)),
                    ],
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }

  Widget _buildGenreAndRhythm() {
    final topGenre = _genres.isEmpty ? null : _genres.first;
    final genreName = topGenre?['genre']?.toString() ?? 'Not enough data';
    final genrePlays = _intValue(topGenre?['play_count']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Your signature sound', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _muted.withValues(alpha: 0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.graphic_eq_rounded, color: _accent, size: 25),
                  const SizedBox(width: 10),
                  Expanded(child: Text(genreName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
                  Text('$genrePlays plays', style: TextStyle(color: _accent, fontWeight: FontWeight.w800, fontSize: 11)),
                ],
              ),
              if (_days != null) ...[
                const SizedBox(height: 15),
                Divider(color: _muted.withValues(alpha: 0.12), height: 1),
                const SizedBox(height: 13),
                _rhythmRow(Icons.wb_twilight_rounded, 'Peak listening time', _topDaypart),
                const SizedBox(height: 10),
                _rhythmRow(Icons.calendar_today_rounded, 'Most active day', _topWeekday),
                const SizedBox(height: 8),
                Text('Rhythm insights use the past 12 months of play-start records.', style: TextStyle(color: _muted, fontSize: 10)),
              ] else ...[
                const SizedBox(height: 8),
                Text('Your all-time leading genre from recorded plays.', style: TextStyle(color: _muted, fontSize: 11)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _rhythmRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 17, color: _accent),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: TextStyle(color: _muted, fontSize: 11))),
        Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      ],
    );
  }

  Widget _emptyCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(17), border: Border.all(color: _muted.withValues(alpha: 0.12))),
      child: Row(
        children: [
          Icon(Icons.music_off_rounded, color: _muted),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: TextStyle(color: _muted, fontSize: 12))),
        ],
      ),
    );
  }

  Widget _buildCopyButton() {
    return FilledButton.icon(
      onPressed: _copyRecap,
      icon: const Icon(Icons.copy_rounded),
      label: const Text('Copy my Wrapped summary'),
      style: FilledButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 18),
      ),
    );
  }

  Widget _buildAccuracyNote() {
    return Text(
      'This recap is generated locally from this profile’s recorded play starts. Estimated listening time uses the full duration of each track per recorded play, so it may be higher than the time actually listened. Rhythm details show the past 12 months only.',
      style: TextStyle(color: _muted, fontSize: 10, height: 1.45),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 40),
            const SizedBox(height: 12),
            const Text('Unable to load your Wrapped recap', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(_error ?? 'Unknown error', textAlign: TextAlign.center, style: TextStyle(color: _muted, fontSize: 11)),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: _loadRecap, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
