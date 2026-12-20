import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../main.dart';
import '../main_navigation.dart';
import '../music_controller.dart';

enum _ProfilePinDialogResult { verified, recovery, cancelled }

class ProfileSelectionScreen extends StatefulWidget {
  /// When false, a single existing profile is opened automatically.
  /// Set true when the user explicitly opens Switch / Manage Profiles.
  final bool forcePicker;

  const ProfileSelectionScreen({super.key, this.forcePicker = false});

  @override
  State<ProfileSelectionScreen> createState() => _ProfileSelectionScreenState();
}

class _ProfileSelectionScreenState extends State<ProfileSelectionScreen> {
  List<Map<String, dynamic>> _profiles = [];
  int _activeProfileId = 1;
  String _activeRole = 'user';
  bool _isLoading = true;
  bool _isOpening = false;

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    try {
      final db = DatabaseHelper.instance;
      final profiles = await db.getProfiles();
      final activeId = await db.getActiveProfileId();
      final activeProfile = await db.getProfileById(activeId);

      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _activeProfileId = activeId;
        _activeRole = activeProfile?['role']?.toString() ?? 'user';
        _isLoading = false;
      });

      // Smart Profile Selection: bypass the chooser when there is only one
      // local profile, unless the user explicitly opened the profile manager.
      if (profiles.length == 1 && !widget.forcePicker) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _activateProfile(profiles.first);
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Unable to load profiles: $error', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Theme.of(context).colorScheme.primary,
      ),
    );
  }

  Future<void> _activateProfile(Map<String, dynamic> profile) async {
    if (_isOpening) return;
    setState(() => _isOpening = true);

    try {
      final profileId = profile['id'] as int;
      final pinEnabled = (profile['pin_enabled'] as int? ?? 0) == 1;
      if (pinEnabled) {
        final verified = await _verifyProfileBeforeOpen(profile);
        if (!verified) {
          if (mounted) setState(() => _isOpening = false);
          return;
        }
      }
      await DatabaseHelper.instance.setActiveProfile(profileId);

      final accentName = profile['accent_color']?.toString() ?? 'Purple';
      accentColorNotifier.value = accentColors[accentName] ?? accentColors['Purple']!;
      final savedMode = profile['theme_mode']?.toString() ?? 'dark';
      themeNotifier.value = savedMode == 'light' ? ThemeMode.light : ThemeMode.dark;

      await context.read<MusicController>().resetForProfileSwitch();
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainNavigation()),
        (route) => false,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _isOpening = false);
        _showMessage('Could not open this profile: $error', isError: true);
      }
    }
  }

  Future<bool> _verifyProfileBeforeOpen(Map<String, dynamic> profile) async {
    final profileId = profile['id'] as int;
    while (mounted) {
      final pinController = TextEditingController();
      String? errorText;
      bool busy = false;
      final result = await showDialog<_ProfilePinDialogResult>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text('Unlock ${profile['display_name'] ?? 'Profile'}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_rounded, size: 38),
                const SizedBox(height: 12),
                TextField(
                  controller: pinController,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: 'Enter 4–6 digit PIN',
                    errorText: errorText,
                    counterText: '',
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: busy
                        ? null
                        : () => Navigator.pop(dialogContext, _ProfilePinDialogResult.recovery),
                    child: const Text('Forgot PIN?'),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, _ProfilePinDialogResult.cancelled),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        final pin = pinController.text.trim();
                        if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
                          setDialogState(() => errorText = 'Enter 4 to 6 digits.');
                          return;
                        }
                        setDialogState(() => busy = true);
                        final valid = await DatabaseHelper.instance.verifyProfilePin(profileId, pin);
                        if (!dialogContext.mounted) return;
                        if (valid) {
                          Navigator.pop(dialogContext, _ProfilePinDialogResult.verified);
                        } else {
                          setDialogState(() {
                            busy = false;
                            errorText = 'Incorrect PIN or temporarily locked. Try again later.';
                          });
                        }
                      },
                child: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Unlock'),
              ),
            ],
          ),
        ),
      );
      pinController.dispose();

      if (result == _ProfilePinDialogResult.verified) return true;
      if (result == _ProfilePinDialogResult.recovery) {
        final recovered = await _recoverProfilePin(profile);
        if (recovered) return true;
        // Return to the PIN prompt if recovery was cancelled or incorrect.
        continue;
      }
      return false;
    }
    return false;
  }

  Future<bool> _recoverProfilePin(Map<String, dynamic> profile) async {
    final profileId = profile['id'] as int;
    final security = await DatabaseHelper.instance.getProfileSecurity(profileId);
    final question = security['recovery_question']?.toString();
    if (question == null || question.isEmpty) {
      _showMessage('No recovery question is configured. Sign in to the Owner profile and reset this PIN.', isError: true);
      return false;
    }

    final answerController = TextEditingController();
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    String? errorText;
    bool busy = false;

    final recovered = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Recover Profile PIN'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(question),
                const SizedBox(height: 12),
                TextField(controller: answerController, decoration: const InputDecoration(labelText: 'Recovery answer')),
                TextField(controller: pinController, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
                  decoration: const InputDecoration(labelText: 'New 4–6 digit PIN', counterText: '')),
                TextField(controller: confirmController, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
                  decoration: const InputDecoration(labelText: 'Confirm new PIN', counterText: '')),
                if (errorText != null) Align(alignment: Alignment.centerLeft, child: Text(errorText!, style: const TextStyle(color: Colors.redAccent))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: busy ? null : () async {
                final newPin = pinController.text.trim();
                if (newPin != confirmController.text.trim() || !RegExp(r'^\d{4,6}$').hasMatch(newPin)) {
                  setDialogState(() => errorText = 'PINs must match and contain 4 to 6 digits.');
                  return;
                }
                setDialogState(() => busy = true);
                try {
                  final ok = await DatabaseHelper.instance.resetProfilePinWithRecovery(
                    profileId: profileId,
                    recoveryAnswer: answerController.text,
                    newPin: newPin,
                  );
                  if (!dialogContext.mounted) return;
                  if (ok) {
                    Navigator.pop(dialogContext, true);
                  } else {
                    setDialogState(() { busy = false; errorText = 'Recovery answer is incorrect or temporarily locked. Try again later.'; });
                  }
                } catch (e) {
                  if (!dialogContext.mounted) return;
                  setDialogState(() { busy = false; errorText = e.toString(); });
                }
              },
              child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Reset PIN'),
            ),
          ],
        ),
      ),
    );
    answerController.dispose();
    pinController.dispose();
    confirmController.dispose();
    if (recovered == true) _showMessage('PIN reset successfully. Enter your new PIN.');
    return recovered == true;
  }

  Future<void> _deleteProfile(Map<String, dynamic> profile) async {
    final name = profile['display_name']?.toString() ?? 'this profile';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete profile?'),
        content: Text('Delete $name and its personal saved-song records and listening history? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await DatabaseHelper.instance.deleteProfile(profile['id'] as int);
      await _loadProfiles();
      _showMessage('Profile deleted.');
    } catch (e) {
      _showMessage(e.toString(), isError: true);
    }
  }

  Future<void> _createProfile() async {
    final nameController = TextEditingController();
    final usernameController = TextEditingController();
    final bioController = TextEditingController();

    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: const Text('Create Profile'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Display name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: usernameController,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bioController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Bio (optional)',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'A new profile starts with its own personal music activity and preferences.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, {
                  'name': nameController.text.trim(),
                  'username': usernameController.text.trim(),
                  'bio': bioController.text.trim(),
                });
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );

    nameController.dispose();
    usernameController.dispose();
    bioController.dispose();

    if (values == null) return;
    if ((values['name'] ?? '').isEmpty || (values['username'] ?? '').isEmpty) {
      _showMessage('Display name and username are required.', isError: true);
      return;
    }

    try {
      await DatabaseHelper.instance.createProfile(
        displayName: values['name']!,
        username: values['username']!,
        bio: values['bio'] ?? '',
      );
      await _loadProfiles();
      _showMessage('Profile created. Select it to continue.');
    } catch (error) {
      _showMessage('Could not create profile: $error', isError: true);
    }
  }

  Future<void> _changeRole(Map<String, dynamic> profile, String role) async {
    try {
      await DatabaseHelper.instance.setProfileRole(profile['id'] as int, role);
      await _loadProfiles();
      _showMessage(role == 'admin' ? 'Admin role assigned.' : 'Admin role removed.');
    } catch (error) {
      _showMessage(error.toString(), isError: true);
    }
  }

  Widget _buildProfileCard(Map<String, dynamic> profile) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final id = profile['id'] as int;
    final isCurrent = id == _activeProfileId;
    final name = profile['display_name']?.toString() ?? 'User';
    final username = profile['username']?.toString() ?? '';
    final role = profile['role']?.toString() ?? 'user';
    final photoPath = profile['photo_path']?.toString();
    final hasPhoto = photoPath != null && photoPath.isNotEmpty && File(photoPath).existsSync();

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _isOpening ? null : () => _activateProfile(profile),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isCurrent ? accent.withValues(alpha: 0.85) : theme.dividerColor.withValues(alpha: 0.25),
              width: isCurrent ? 1.6 : 1,
            ),
            gradient: isCurrent
                ? LinearGradient(
                    colors: [accent.withValues(alpha: 0.16), theme.colorScheme.surface],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 29,
                    backgroundColor: accent.withValues(alpha: 0.18),
                    backgroundImage: hasPhoto ? FileImage(File(photoPath!)) : null,
                    child: hasPhoto ? null : Icon(Icons.person_rounded, color: accent, size: 30),
                  ),
                  const Spacer(),
                  if (_activeRole == 'owner' && role != 'owner')
                    PopupMenuButton<String>(
                      tooltip: 'Manage role',
                      onSelected: (value) {
                        if (value == 'delete') {
                          _deleteProfile(profile);
                        } else {
                          _changeRole(profile, value);
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'admin', child: Text('Make Admin')),
                        const PopupMenuItem(value: 'user', child: Text('Set as User')),
                        const PopupMenuDivider(),
                        const PopupMenuItem(value: 'delete', child: Text('Delete Profile', style: TextStyle(color: Colors.redAccent))),
                      ],
                      child: Icon(Icons.more_horiz_rounded, color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
                    ),
                  if ((profile['pin_enabled'] as int? ?? 0) == 1)
                    Padding(padding: const EdgeInsets.only(right: 8), child: Icon(Icons.lock_rounded, color: accent, size: 18)),
                  if (isCurrent) Icon(Icons.check_circle_rounded, color: accent),
                ],
              ),
              const SizedBox(height: 13),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(username, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: accent)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(role.toUpperCase(), style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Who's Listening?", style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: false,
        automaticallyImplyLeading: widget.forcePicker,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(
                          colors: [accent.withValues(alpha: 0.24), theme.colorScheme.surface],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.headphones_rounded, color: accent, size: 32),
                          const SizedBox(height: 12),
                          Text('Choose your music space', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                          const SizedBox(height: 5),
                          Text('Each profile keeps its own preferences and listening activity.',
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.65))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(child: Text('YOUR PROFILES', style: theme.textTheme.labelLarge?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w800))),
                        Text('${_profiles.length} profiles', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.55))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_profiles.isEmpty)
                      const Center(child: Text('No profiles found. Create your first profile.'))
                    else
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _profiles.length,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.96,
                        ),
                        itemBuilder: (context, index) => _buildProfileCard(_profiles[index]),
                      ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: _isOpening ? null : _createProfile,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Create New Profile'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        foregroundColor: accent,
                        side: BorderSide(color: accent.withValues(alpha: 0.55)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                    ),
                    if (_activeRole == 'owner') ...[
                      const SizedBox(height: 10),
                      Text('Owner can assign or remove Admin access from the profile menu.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
                    ],
                  ],
                ),
                if (_isOpening)
                  Positioned.fill(
                    child: ColoredBox(
                      color: theme.scaffoldBackgroundColor.withValues(alpha: 0.65),
                      child: Center(child: CircularProgressIndicator(color: accent)),
                    ),
                  ),
              ],
            ),
    );
  }
}
