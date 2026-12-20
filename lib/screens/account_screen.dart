import 'dart:io';

import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import 'login_screen.dart';
import 'music_insights_screen.dart';
import 'profile_screen.dart';
import 'profile_selection_screen.dart';
import 'profile_security_screen.dart';
import 'settings_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  int savedSongsCount = 0;

  Map<String, dynamic>? userProfile;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAccountData();
  }

  Future<void> _loadAccountData() async {
    try {
      final profile = await DatabaseHelper.instance.getUserProfile();
      final songs = await DatabaseHelper.instance.getAllSongs();

      if (!mounted) return;

      setState(() {
        userProfile = profile;
        savedSongsCount = songs.length;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      debugPrint('Error loading account: $e');
    }
  }

  Future<void> _openEditProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ProfileScreen(),
      ),
    );

    // Refresh profile selepas kembali daripada Edit Profile.
    await _loadAccountData();
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = Theme.of(context).scaffoldBackgroundColor;
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final primaryColor = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;

    final displayName =
        userProfile?['display_name'] ?? 'Ameer';

    final username =
        userProfile?['username'] ?? '@ameermusic';

    final photoPath = userProfile?['photo_path'];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Account',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? Colors.white12
                            : Colors.black12,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 35,
                          backgroundColor:
                              primaryColor.withValues(alpha: 0.2),
                          backgroundImage:
                              photoPath != null &&
                                      photoPath.toString().isNotEmpty &&
                                      File(photoPath).existsSync()
                                  ? FileImage(File(photoPath))
                                  : null,
                          child: photoPath == null ||
                                  photoPath.toString().isEmpty ||
                                  !File(photoPath).existsSync()
                              ? Icon(
                                  Icons.person,
                                  size: 40,
                                  color: primaryColor,
                                )
                              : null,
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                username,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  Text(
                    'Account Information',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textColor.withValues(alpha: 0.7),
                    ),
                  ),

                  const SizedBox(height: 10),

                  Container(
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark
                            ? Colors.white12
                            : Colors.black12,
                      ),
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow(
                          context,
                          'Member since',
                          'Jan 2026',
                        ),
                        const Divider(height: 1),
                        _buildInfoRow(
                          context,
                          'Saved songs',
                          '$savedSongsCount',
                        ),
                        const Divider(height: 1),
                        _buildInfoRow(
                          context,
                          'Playlists',
                          '5',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  _buildShortcut(
                    context,
                    Icons.edit_outlined,
                    'Edit Profile',
                    _openEditProfile,
                  ),

                  const SizedBox(height: 10),

                  _buildShortcut(
                    context,
                    Icons.switch_account_rounded,
                    'Switch / Manage Profiles',
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ProfileSelectionScreen(forcePicker: true),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 10),

                  _buildShortcut(
                    context,
                    Icons.security_rounded,
                    'Profile Security',
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ProfileSecurityScreen(),
                        ),
                      ).then((_) => _loadAccountData());
                    },
                  ),

                  const SizedBox(height: 10),

                  _buildShortcut(
                    context,
                    Icons.insights_rounded,
                    'Music Insights',
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MusicInsightsScreen(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 10),

                  _buildShortcut(
                    context,
                    Icons.settings_outlined,
                    'Settings',
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 35),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Colors.redAccent,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      },
                      child: const Text(
                        'Log Out',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.grey),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcut(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    return ListTile(
      tileColor: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isDark ? Colors.white12 : Colors.black12,
        ),
      ),
      leading: Icon(
        icon,
        color: Theme.of(context).primaryColor,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black87,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right,
        color: Colors.grey,
      ),
      onTap: onTap,
    );
  }
}