import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../main.dart';
import '../music_controller.dart';
import 'login_screen.dart';
import 'profile_security_screen.dart';
import 'storage_management_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isDarkMode = true;
  String _selectedAccentName = 'Purple';

  bool _autoPlayNext = true;
  bool _shuffleOnStart = false;
  bool _crossfadeEnabled = false;
  int _crossfadeSeconds = 5;
  double _playbackSpeed = 1.0;
  String _repeatMode = 'off';

  @override
  void initState() {
    super.initState();
    _loadAppearance();
  }

  Future<void> _loadAppearance() async {
    try {
      final profile = await DatabaseHelper.instance.getUserProfile();
      final accentName = profile?['accent_color']?.toString() ?? 'Purple';
      final mode = profile?['theme_mode']?.toString() ?? 'dark';
      final playback = await DatabaseHelper.instance.getPlaybackPreferences();

      if (!mounted) return;
      setState(() {
        _selectedAccentName = accentColors.containsKey(accentName)
            ? accentName
            : 'Purple';
        _isDarkMode = mode != 'light';
        _autoPlayNext = (playback['auto_play_next'] as num? ?? 1) != 0;
        _shuffleOnStart = (playback['shuffle_on_start'] as num? ?? 0) != 0;
        _crossfadeEnabled = (playback['crossfade_enabled'] as num? ?? 0) != 0;
        final savedSeconds = (playback['crossfade_seconds'] as num? ?? 5).toInt();
        _crossfadeSeconds = [3, 5, 8, 10].contains(savedSeconds) ? savedSeconds : 5;
        _playbackSpeed = (playback['playback_speed'] as num? ?? 1.0)
            .toDouble()
            .clamp(0.5, 2.0)
            .toDouble();
        final savedRepeat = playback['repeat_mode']?.toString() ?? 'off';
        _repeatMode = ['off', 'all', 'one'].contains(savedRepeat) ? savedRepeat : 'off';
        _isLoading = false;
      });

      accentColorNotifier.value = accentColors[_selectedAccentName]!;
      themeNotifier.value = _isDarkMode ? ThemeMode.dark : ThemeMode.light;
      await context.read<MusicController>().applyPlaybackPreferences(
        autoPlayNext: _autoPlayNext,
        shuffleOnStart: _shuffleOnStart,
        playbackSpeed: _playbackSpeed,
        crossfadeEnabled: _crossfadeEnabled,
        crossfadeSeconds: _crossfadeSeconds,
        repeatMode: _repeatMode,
        persist: false,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Could not load appearance settings: $error', isError: true);
    }
  }

  Future<void> _setThemeMode(bool useDarkMode) async {
    if (_isSaving || useDarkMode == _isDarkMode) return;
    final previousMode = _isDarkMode;

    setState(() => _isSaving = true);
    try {
      await DatabaseHelper.instance.saveThemeMode(
        useDarkMode ? 'dark' : 'light',
      );
      if (!mounted) return;
      setState(() => _isDarkMode = useDarkMode);
      themeNotifier.value = useDarkMode ? ThemeMode.dark : ThemeMode.light;
      _showMessage(useDarkMode ? 'Dark mode enabled.' : 'Light mode enabled.');
    } catch (error) {
      if (!mounted) return;
      themeNotifier.value = previousMode ? ThemeMode.dark : ThemeMode.light;
      _showMessage('Could not save theme preference: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _setAccentColor(String name) async {
    if (_isSaving || name == _selectedAccentName) return;
    final previousName = _selectedAccentName;
    final previousColor = accentColors[previousName] ?? accentColors['Purple']!;

    setState(() => _isSaving = true);
    try {
      await DatabaseHelper.instance.saveAccentColor(name);
      if (!mounted) return;
      setState(() => _selectedAccentName = name);
      accentColorNotifier.value = accentColors[name]!;
      _showMessage('$name accent applied to this profile.');
    } catch (error) {
      accentColorNotifier.value = previousColor;
      if (!mounted) return;
      _showMessage('Could not save accent colour: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _savePlaybackPreferences() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await context.read<MusicController>().applyPlaybackPreferences(
        autoPlayNext: _autoPlayNext,
        shuffleOnStart: _shuffleOnStart,
        playbackSpeed: _playbackSpeed,
        crossfadeEnabled: _crossfadeEnabled,
        crossfadeSeconds: _crossfadeSeconds,
        repeatMode: _repeatMode,
      );
      _showMessage('Playback preferences saved for this profile.');
    } catch (error) {
      _showMessage('Could not save playback preferences: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _resetAppearance() async {
    final shouldReset = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset appearance?'),
        content: const Text(
          'This profile will return to the Zing default appearance: Dark mode with Purple accent.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (shouldReset != true || !mounted) return;
    setState(() => _isSaving = true);
    try {
      await DatabaseHelper.instance.saveAccentColor('Purple');
      await DatabaseHelper.instance.saveThemeMode('dark');
      if (!mounted) return;
      setState(() {
        _selectedAccentName = 'Purple';
        _isDarkMode = true;
      });
      accentColorNotifier.value = accentColors['Purple']!;
      themeNotifier.value = ThemeMode.dark;
      _showMessage('Appearance reset to Zing defaults.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not reset appearance: $error', isError: true);
      await _loadAppearance();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final foreground = theme.colorScheme.onSurface;
    final muted = foreground.withValues(alpha: 0.62);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                _sectionLabel('APPEARANCE', accent),
                const SizedBox(height: 12),
                _settingsCard(
                  context,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                      child: Row(
                        children: [
                          _iconBox(context, Icons.brightness_6_rounded, accent),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Theme mode',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _isDarkMode ? 'Dark appearance' : 'Light appearance',
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: _themeChoice(
                              context,
                              label: 'Dark',
                              icon: Icons.dark_mode_rounded,
                              selected: _isDarkMode,
                              onTap: _isSaving ? null : () => _setThemeMode(true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _themeChoice(
                              context,
                              label: 'Light',
                              icon: Icons.light_mode_rounded,
                              selected: !_isDarkMode,
                              onTap: _isSaving ? null : () => _setThemeMode(false),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Row(
                        children: [
                          _iconBox(context, Icons.palette_outlined, accent),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Accent colour',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Choose the highlight colour for this profile.',
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _selectedAccentName,
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                      child: Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: accentColors.entries.map((entry) {
                          final selected = entry.key == _selectedAccentName;
                          return _accentChoice(
                            context,
                            name: entry.key,
                            color: entry.value,
                            selected: selected,
                            onTap: _isSaving ? null : () => _setAccentColor(entry.key),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.devices_rounded, color: accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Appearance is saved separately for each local profile and stays on this device.',
                          style: TextStyle(color: foreground, fontSize: 12, height: 1.45),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _isSaving ? null : _resetAppearance,
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('Reset appearance'),
                  ),
                ),
                const SizedBox(height: 24),
                _sectionLabel('PLAYBACK EXPERIENCE', accent),
                const SizedBox(height: 12),
                _settingsCard(
                  context,
                  children: [
                    SwitchListTile(
                      secondary: _iconBox(context, Icons.skip_next_rounded, accent),
                      title: const Text(
                        'Auto-play next track',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Automatically continue through the current queue.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      value: _autoPlayNext,
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              setState(() => _autoPlayNext = value);
                              _savePlaybackPreferences();
                            },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      secondary: _iconBox(context, Icons.shuffle_rounded, accent),
                      title: const Text(
                        'Shuffle new collections',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Start a collection in a shuffled order unless a play action specifies otherwise.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      value: _shuffleOnStart,
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              setState(() => _shuffleOnStart = value);
                              _savePlaybackPreferences();
                            },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      secondary: _iconBox(context, Icons.graphic_eq_rounded, accent),
                      title: const Text(
                        'Crossfade',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Blend the ending of one track into the next.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      value: _crossfadeEnabled,
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              setState(() => _crossfadeEnabled = value);
                              _savePlaybackPreferences();
                            },
                    ),
                    if (_crossfadeEnabled)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Crossfade duration',
                                style: TextStyle(color: muted, fontSize: 13),
                              ),
                            ),
                            DropdownButton<int>(
                              value: _crossfadeSeconds,
                              items: const [3, 5, 8, 10]
                                  .map(
                                    (seconds) => DropdownMenuItem<int>(
                                      value: seconds,
                                      child: Text('${seconds}s'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: _isSaving
                                  ? null
                                  : (value) {
                                      if (value == null) return;
                                      setState(() => _crossfadeSeconds = value);
                                      _savePlaybackPreferences();
                                    },
                            ),
                          ],
                        ),
                      ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          _iconBox(context, Icons.speed_rounded, accent),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Default playback speed',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  'Applied when Zing Music starts.',
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          DropdownButton<double>(
                            value: _playbackSpeed,
                            items: const [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                                .map(
                                  (speed) => DropdownMenuItem<double>(
                                    value: speed,
                                    child: Text('${speed}x'),
                                  ),
                                )
                                .toList(),
                            onChanged: _isSaving
                                ? null
                                : (value) {
                                    if (value == null) return;
                                    setState(() => _playbackSpeed = value);
                                    _savePlaybackPreferences();
                                  },
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          _iconBox(context, Icons.repeat_rounded, accent),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Default repeat mode',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  'Used when the player is initialised.',
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          DropdownButton<String>(
                            value: _repeatMode,
                            items: const [
                              DropdownMenuItem(value: 'off', child: Text('Off')),
                              DropdownMenuItem(value: 'all', child: Text('All')),
                              DropdownMenuItem(value: 'one', child: Text('One')),
                            ],
                            onChanged: _isSaving
                                ? null
                                : (value) {
                                    if (value == null) return;
                                    setState(() => _repeatMode = value);
                                    _savePlaybackPreferences();
                                  },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _sectionLabel('ACCOUNT & SECURITY', accent),
                const SizedBox(height: 12),
                _settingsCard(
                  context,
                  children: [
                    ListTile(
                      leading: _iconBox(context, Icons.shield_outlined, accent),
                      title: const Text(
                        'Profile Security',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Manage your profile PIN and recovery options',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ProfileSecurityScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: _iconBox(context, Icons.lock_outline_rounded, accent),
                      title: const Text(
                        'Local data & privacy',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Your music library and profile data are stored locally.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      onTap: () => _showLocalPrivacyInfo(context),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                _sectionLabel('STORAGE & DATA', accent),
                const SizedBox(height: 12),
                _settingsCard(
                  context,
                  children: [
                    ListTile(
                      leading: _iconBox(context, Icons.storage_rounded, accent),
                      title: const Text(
                        'Storage & data management',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'View imported media usage and manage listening history',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const StorageManagementScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                _sectionLabel('ABOUT', accent),
                const SizedBox(height: 12),
                _settingsCard(
                  context,
                  children: [
                    ListTile(
                      leading: _iconBox(context, Icons.info_outline_rounded, accent),
                      title: const Text(
                        'About Zing Music',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Version 1.0.0 · Your personal music listening space',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      onTap: () => _showAbout(context),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text(
                      'Log Out',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.45)),
                      backgroundColor: Colors.redAccent.withValues(alpha: 0.06),
                    ),
                    onPressed: () => Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    'Made for music lovers',
                    style: TextStyle(color: muted.withValues(alpha: 0.8), fontSize: 11),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _sectionLabel(String text, Color accent) => Text(
        text,
        style: TextStyle(
          color: accent,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
      );

  Widget _settingsCard(BuildContext context, {required List<Widget> children}) =>
      Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: Theme.of(context).brightness == Brightness.dark ? 0.12 : 0.04,
              ),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Column(children: children),
      );

  Widget _iconBox(BuildContext context, IconData icon, Color accent) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: accent, size: 20),
      );

  Widget _themeChoice(
    BuildContext context, {
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    final accent = Theme.of(context).colorScheme.primary;
    final foreground = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: selected ? accent.withValues(alpha: 0.13) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accent : foreground.withValues(alpha: 0.12),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: selected ? accent : foreground),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: selected ? accent : foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 6),
                Icon(Icons.check_circle_rounded, size: 16, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _accentChoice(
    BuildContext context, {
    required String name,
    required Color color,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    final foreground = Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: name,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: selected ? 46 : 42,
                height: selected ? 46 : 42,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? foreground : Colors.transparent,
                    width: selected ? 2.5 : 0,
                  ),
                  boxShadow: selected
                      ? [BoxShadow(color: color.withValues(alpha: 0.32), blurRadius: 12)]
                      : null,
                ),
                child: selected
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 23)
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                name,
                style: TextStyle(
                  color: selected ? color : foreground.withValues(alpha: 0.75),
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLocalPrivacyInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Local data & privacy'),
        content: const Text(
          'Zing Music stores its local profiles, playlists, favourites, listening history and imported media in app storage on this device. These local files may be removed if the app data is cleared or the app is uninstalled. Create a backup before uninstalling or resetting the app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Zing Music'),
        content: const Text(
          'A personal music listening space with local music, playlists and profile-based preferences.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
