import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../song_data.dart';
import '../music_controller.dart';
import 'song_screen.dart';
import '../widgets/press_scale.dart';
import '../widgets/song_artwork.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();

  int selectedCategoryIndex = 0;

  List<String> recentSearches = [];

  String get selectedCategory {
    switch (selectedCategoryIndex) {
      case 1:
        return 'Artists';
      case 2:
        return 'Albums';
      default:
        return 'Songs';
    }
  }

  List<SongInfo> get _catalog => context.read<MusicController>().allSongs;

  List<SongInfo> get matchingSongs {
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return _catalog;
    }

    return _catalog.where((song) {
      return song.title.toLowerCase().contains(query) ||
          song.artist.toLowerCase().contains(query) ||
          song.album.toLowerCase().contains(query);
    }).toList();
  }

  List<String> get matchingArtists {
    final artists = _catalog.map((song) => song.artist).toSet().toList();
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) return artists;

    return artists
        .where((artist) => artist.toLowerCase().contains(query))
        .toList();
  }

  List<String> get matchingAlbums {
    final albums = _catalog.map((song) => song.album).toSet().toList();
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) return albums;

    return albums
        .where((album) => album.toLowerCase().contains(query))
        .toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectCategory(int index) {
    setState(() {
      selectedCategoryIndex = index;
    });
  }

  void _addRecentSearch(String query) {
    final value = query.trim();

    if (value.isEmpty) return;

    setState(() {
      recentSearches.remove(value);
      recentSearches.insert(0, value);

      if (recentSearches.length > 5) {
        recentSearches.removeLast();
      }
    });
  }

  void _searchRecent(String query) {
    setState(() {
      _searchController.text = query;
    });
  }

  void _playSong(SongInfo song) {
    _addRecentSearch(song.title);

    Provider.of<MusicController>(
      context,
      listen: false,
    ).playSong(song);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SongScreen(
          title: song.title,
          artist: song.artist,
          selectedSong: song,
        ),
      ),
    );
  }

  void _searchArtist(String artist) {
    setState(() {
      selectedCategoryIndex = 0;
      _searchController.text = artist;
    });

    _addRecentSearch(artist);
  }

  void _searchAlbum(String album) {
    setState(() {
      selectedCategoryIndex = 0;
      _searchController.text = album;
    });

    _addRecentSearch(album);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when imported songs are added to the music catalogue.
    context.watch<MusicController>().allSongs;
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onSurface;
    final muted = foreground.withValues(alpha: 0.62);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER
              Text(
                'Search',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: foreground,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

             // SEARCH BAR
Container(
  height: 52,
  padding: const EdgeInsets.symmetric(horizontal: 15),
  decoration: BoxDecoration(
    color: theme.colorScheme.surface,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(
      color: foreground.withValues(alpha: 0.10),
    ),
  ),
  child: TextField(
    controller: _searchController,
    cursorColor: theme.colorScheme.primary,
    style: TextStyle(
      color: foreground,
      fontSize: 14,
    ),
    onChanged: (_) => setState(() {}),
    onSubmitted: _addRecentSearch,
    decoration: InputDecoration(
      icon: Icon(Icons.search, color: foreground),
      hintText: 'What do you want to play?',
      hintStyle: TextStyle(
        color: muted,
        fontSize: 14,
      ),
      border: InputBorder.none,
      suffixIcon: _searchController.text.isNotEmpty
          ? IconButton(
              onPressed: () {
                setState(() {
                  _searchController.clear();
                });
              },
              icon: Icon(Icons.close, color: muted),
            )
          : null,
    ),
  ),
),

              const SizedBox(height: 25),

              // CATEGORY TABS
              Row(
                children: [
                  _buildCategoryTab('Songs', 0),
                  const SizedBox(width: 10),
                  _buildCategoryTab('Artists', 1),
                  const SizedBox(width: 10),
                  _buildCategoryTab('Albums', 2),
                ],
              ),

              const SizedBox(height: 20),

              // SEARCH RESULTS
              Text(
                _searchController.text.isEmpty
                    ? 'Your Music'
                    : 'Search Results',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: foreground,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final slide = Tween<Offset>(
                    begin: const Offset(0, 0.025),
                    end: Offset.zero,
                  ).animate(animation);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(position: slide, child: child),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey<int>(selectedCategoryIndex),
                  child: _buildSearchResults(),
                ),
              ),

              const SizedBox(height: 30),

              // RECENT SEARCHES
              if (recentSearches.isNotEmpty) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Searches',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: foreground,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          recentSearches.clear();
                        });
                      },
                      child: Text(
  'Clear',
  style: TextStyle(
    color: Theme.of(context).colorScheme.primary,
    fontSize: 13,
  ),
),
                    ),
                  ],
                ),

                const SizedBox(height: 5),

                ...recentSearches.map(_buildRecentSearchItem),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // CATEGORY TAB
  Widget _buildCategoryTab(String label, int index) {
    final isSelected = selectedCategoryIndex == index;

    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return PressScale(
      pressedScale: 0.94,
      child: GestureDetector(
        onTap: () => _selectCategory(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: isSelected ? accent : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? accent.withValues(alpha: 0.95)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.07),
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : const [],
          ),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 180),
            style: TextStyle(
              color: isSelected
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.onSurface.withValues(alpha: 0.78),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }

  // SEARCH RESULTS
  Widget _buildSearchResults() {
    if (selectedCategoryIndex == 0) {
      final results = matchingSongs;

      if (results.isEmpty) return _buildEmptyResult();

      return Column(
        children: results.map((song) {
          return _buildResultRow(
            title: song.title,
            subtitle: '${song.artist} • ${song.album}',
            song: song,
            onTap: () => _playSong(song),
          );
        }).toList(),
      );
    }

    if (selectedCategoryIndex == 1) {
      final results = matchingArtists;

      if (results.isEmpty) return _buildEmptyResult();

      return Column(
        children: results.map((artist) {
          final song = _catalog.firstWhere(
            (item) => item.artist == artist,
          );

          return _buildResultRow(
            title: artist,
            subtitle: 'Artist',
            song: song,
            isArtist: true,
            onTap: () => _searchArtist(artist),
          );
        }).toList(),
      );
    }

    final results = matchingAlbums;

    if (results.isEmpty) return _buildEmptyResult();

    return Column(
      children: results.map((album) {
        final song = _catalog.firstWhere(
          (item) => item.album == album,
        );

        return _buildResultRow(
          title: album,
          subtitle: song.artist,
          song: song,
          onTap: () => _searchAlbum(album),
        );
      }).toList(),
    );
  }

  // RESULT ROW
  Widget _buildResultRow({
    required String title,
    required String subtitle,
    required SongInfo song,
    required VoidCallback onTap,
    bool isArtist = false,
  }) {
    final theme = Theme.of(context);

    return PressScale(
      pressedScale: 0.985,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(isArtist ? 50 : 7),
                child: SongArtwork(song: song, width: 55, height: 55),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.58),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isArtist ? Icons.person_outline_rounded : Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.38),
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // EMPTY RESULT
  Widget _buildEmptyResult() {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onSurface;
    final muted = foreground.withValues(alpha: 0.62);
    final subtle = foreground.withValues(alpha: 0.42);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 35),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off, color: subtle, size: 45),
            const SizedBox(height: 12),
            Text(
              'No results found',
              style: TextStyle(color: foreground, fontSize: 14),
            ),
            const SizedBox(height: 5),
            Text(
              'Try searching for another song or artist.',
              style: TextStyle(color: muted, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // RECENT SEARCH ITEM
  Widget _buildRecentSearchItem(String query) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onSurface;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        Icons.history,
        color: foreground.withValues(alpha: 0.42),
        size: 21,
      ),
      title: Text(
        query,
        style: TextStyle(
          color: foreground.withValues(alpha: 0.82),
          fontSize: 13,
        ),
      ),
      trailing: IconButton(
        onPressed: () {
          setState(() {
            recentSearches.remove(query);
          });
        },
        icon: Icon(
          Icons.close,
          color: foreground.withValues(alpha: 0.42),
          size: 18,
        ),
      ),
      onTap: () => _searchRecent(query),
    );
  }
}