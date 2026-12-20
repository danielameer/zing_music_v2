import 'package:flutter/material.dart';

import 'screens/account_screen.dart';
import 'screens/genre_screen.dart';
import 'screens/home_screen.dart';
import 'screens/library_screen.dart';
import 'screens/search_screen.dart';
import 'widgets/global_mini_player.dart';
import 'widgets/press_scale.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  late final AnimationController _tabTransitionController;

  // Keep every tab mounted so scroll positions and form state are preserved.
  final List<Widget> _screens = const [
    HomeScreen(),
    SearchScreen(),
    LibraryScreen(),
    GenreScreen(title: 'Explore Genres'),
    AccountScreen(),
  ];

  static const List<_NavigationDestination> _destinations = [
    _NavigationDestination(Icons.home_rounded, 'Home'),
    _NavigationDestination(Icons.search_rounded, 'Search'),
    _NavigationDestination(Icons.library_music_rounded, 'Library'),
    _NavigationDestination(Icons.explore_rounded, 'Explore'),
    _NavigationDestination(Icons.person_rounded, 'Account'),
  ];

  @override
  void initState() {
    super.initState();
    _tabTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 1,
    );
  }

  @override
  void dispose() {
    _tabTransitionController.dispose();
    super.dispose();
  }

  void _onTabTapped(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
    _tabTransitionController.forward(from: 0);
  }

  Widget _buildNavigationItem(
    BuildContext context,
    int index,
    ThemeData theme,
  ) {
    final selected = _currentIndex == index;
    final accent = theme.colorScheme.primary;
    final foreground = theme.colorScheme.onSurface;
    final destination = _destinations[index];

    return Expanded(
      child: PressScale(
        pressedScale: 0.91,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _onTabTapped(index),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 230),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withValues(alpha: 0.16)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: AnimatedScale(
                      scale: selected ? 1.06 : 1,
                      duration: const Duration(milliseconds: 230),
                      curve: Curves.easeOutBack,
                      child: Icon(
                        destination.icon,
                        size: 22,
                        color: selected
                            ? accent
                            : foreground.withValues(alpha: 0.58),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                      color: selected
                          ? accent
                          : foreground.withValues(alpha: 0.58),
                    ),
                    child: Text(destination.label),
                  ),
                  const SizedBox(height: 3),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 230),
                    curve: Curves.easeOutCubic,
                    height: 3,
                    width: selected ? 15 : 4,
                    decoration: BoxDecoration(
                      color: selected ? accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(7, 5, 7, 4),
          child: Row(
            children: List.generate(
              _destinations.length,
              (index) => _buildNavigationItem(context, index, theme),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final transition = CurvedAnimation(
      parent: _tabTransitionController,
      curve: Curves.easeOutCubic,
    );

    return Scaffold(
      body: FadeTransition(
        opacity: Tween<double>(begin: 0.72, end: 1).animate(transition),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.012),
            end: Offset.zero,
          ).animate(transition),
          child: IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GlobalMiniPlayer(),
          _buildBottomBar(theme),
        ],
      ),
    );
  }
}

class _NavigationDestination {
  final IconData icon;
  final String label;

  const _NavigationDestination(this.icon, this.label);
}
