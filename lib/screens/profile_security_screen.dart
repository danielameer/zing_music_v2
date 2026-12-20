import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class ProfileSecurityScreen extends StatefulWidget {
  const ProfileSecurityScreen({super.key});

  @override
  State<ProfileSecurityScreen> createState() => _ProfileSecurityScreenState();
}

class _ProfileSecurityScreenState extends State<ProfileSecurityScreen> {
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _profiles = [];
  bool _loading = true;
  bool _busy = false;

  static const List<String> _questions = [
    'What was your first music artist?',
    'What is your favourite album?',
    'What city were you born in?',
    'What was the name of your first school?',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final db = DatabaseHelper.instance;
      final profile = await db.getUserProfile();
      final profiles = await db.getProfiles();
      if (!mounted) return;
      setState(() { _profile = profile; _profiles = profiles; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Could not load profile security: $e', error: true);
    }
  }

  void _message(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? Colors.redAccent : Theme.of(context).colorScheme.primary,
    ));
  }

  Future<void> _configurePin() async {
    final current = _profile;
    if (current == null) return;
    final enabled = (current['pin_enabled'] as int? ?? 0) == 1;
    final currentPin = TextEditingController();
    final pin = TextEditingController();
    final confirm = TextEditingController();
    final answer = TextEditingController();
    String question = _questions.first;
    String? errorText;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(enabled ? 'Change Profile PIN' : 'Set Profile PIN'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (enabled) TextField(controller: currentPin, obscureText: true, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Current PIN')),
                TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
                  decoration: const InputDecoration(labelText: 'New PIN (4–6 digits)', counterText: '')),
                TextField(controller: confirm, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
                  decoration: const InputDecoration(labelText: 'Confirm PIN', counterText: '')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: question,
                  decoration: const InputDecoration(labelText: 'Recovery question'),
                  items: _questions.map((q) => DropdownMenuItem(value: q, child: Text(q, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (value) { if (value != null) setDialogState(() => question = value); },
                ),
                TextField(controller: answer, decoration: const InputDecoration(labelText: 'Recovery answer')),
                if (errorText != null) Align(alignment: Alignment.centerLeft, child: Text(errorText!, style: const TextStyle(color: Colors.redAccent))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final newPin = pin.text.trim();
                if (enabled && !await DatabaseHelper.instance.verifyProfilePin(current['id'] as int, currentPin.text.trim())) {
                  setDialogState(() => errorText = 'Current PIN is incorrect or locked.');
                  return;
                }
                if (!RegExp(r'^\d{4,6}$').hasMatch(newPin) || newPin != confirm.text.trim()) {
                  setDialogState(() => errorText = 'PINs must match and contain 4 to 6 digits.');
                  return;
                }
                if (answer.text.trim().length < 3) {
                  setDialogState(() => errorText = 'Recovery answer must contain at least 3 characters.');
                  return;
                }
                try {
                  await DatabaseHelper.instance.setProfilePin(
                    profileId: current['id'] as int,
                    pin: newPin,
                    recoveryQuestion: question,
                    recoveryAnswer: answer.text,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                } catch (e) {
                  setDialogState(() => errorText = e.toString());
                }
              },
              child: const Text('Save PIN'),
            ),
          ],
        ),
      ),
    );
    currentPin.dispose(); pin.dispose(); confirm.dispose(); answer.dispose();
    if (result == true) {
      await _load();
      _message('Profile PIN saved securely.');
    }
  }

  Future<void> _disablePin() async {
    final pin = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Turn off Profile Lock'),
        content: TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Enter current PIN')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, pin.text.trim()), child: const Text('Turn Off')),
        ],
      ),
    );
    if (result == null || _profile == null) { pin.dispose(); return; }
    try {
      await DatabaseHelper.instance.disableProfilePin(profileId: _profile!['id'] as int, currentPin: result);
      await _load();
      _message('Profile Lock turned off.');
    } catch (e) {
      _message(e.toString(), error: true);
    } finally { pin.dispose(); }
  }

  Future<void> _ownerResetPin(Map<String, dynamic> target) async {
    final pin = TextEditingController();
    final confirm = TextEditingController();
    String? errorText;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Reset PIN for ${target['display_name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
                decoration: const InputDecoration(labelText: 'New 4–6 digit PIN', counterText: '')),
              TextField(controller: confirm, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
                decoration: const InputDecoration(labelText: 'Confirm PIN', counterText: '')),
              if (errorText != null) Text(errorText!, style: const TextStyle(color: Colors.redAccent)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () async {
              final value = pin.text.trim();
              if (!RegExp(r'^\d{4,6}$').hasMatch(value) || value != confirm.text.trim()) {
                setDialogState(() => errorText = 'PINs must match and contain 4 to 6 digits.');
                return;
              }
              try {
                await DatabaseHelper.instance.resetProfilePinAsOwner(targetProfileId: target['id'] as int, newPin: value);
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } catch (e) {
                setDialogState(() => errorText = e.toString());
              }
            }, child: const Text('Reset PIN')),
          ],
        ),
      ),
    );
    pin.dispose(); confirm.dispose();
    if (ok == true) _message('PIN reset for ${target['display_name']}.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final profile = _profile;
    final isEnabled = (profile?['pin_enabled'] as int? ?? 0) == 1;
    final isOwner = profile?['role'] == 'owner';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile Security')),
      body: profile == null
          ? const Center(child: Text('Profile not found.'))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: theme.dividerColor.withValues(alpha: 0.25)),
                  ),
                  child: Row(children: [
                    Icon(isEnabled ? Icons.lock_rounded : Icons.lock_open_rounded, color: theme.colorScheme.primary, size: 34),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(profile['display_name']?.toString() ?? 'Profile', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(isEnabled ? 'This profile requires a PIN when opened.' : 'This profile is currently not locked.', style: theme.textTheme.bodySmall),
                    ])),
                    Icon(isEnabled ? Icons.verified_user_rounded : Icons.shield_outlined, color: theme.colorScheme.primary),
                  ]),
                ),
                const SizedBox(height: 18),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  tileColor: theme.colorScheme.surface,
                  leading: Icon(isEnabled ? Icons.password_rounded : Icons.lock_outline_rounded, color: theme.colorScheme.primary),
                  title: Text(isEnabled ? 'Change PIN' : 'Set Profile PIN'),
                  subtitle: const Text('Use a 4–6 digit PIN and configure a recovery question.'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busy ? null : _configurePin,
                ),
                if (isEnabled) ...[
                  const SizedBox(height: 10),
                  ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    tileColor: theme.colorScheme.surface,
                    leading: const Icon(Icons.lock_open_rounded, color: Colors.orangeAccent),
                    title: const Text('Turn Off Profile Lock'),
                    subtitle: const Text('You must enter the current PIN.'),
                    onTap: _busy ? null : _disablePin,
                  ),
                ],
                const SizedBox(height: 22),
                Text('SECURITY NOTES', style: theme.textTheme.labelLarge?.copyWith(letterSpacing: 1.1, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('• Profile PINs and recovery answers are stored as salted PBKDF2-HMAC-SHA256 hashes, not plain text.\n• Five incorrect PIN or recovery attempts trigger a one-minute lockout.\n• Account passwords use PBKDF2-HMAC-SHA256; older password hashes are upgraded after the next successful login.\n• Five incorrect account sign-in attempts trigger a one-minute lockout.\n• The profile PIN is requested when the profile is opened after app restart.'),
                if (isOwner) ...[
                  const SizedBox(height: 28),
                  Text('OWNER PIN RECOVERY', style: theme.textTheme.labelLarge?.copyWith(letterSpacing: 1.1, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('As Owner, you can reset a PIN for another profile. The Owner profile itself must use its recovery question.'),
                  const SizedBox(height: 8),
                  ..._profiles.where((p) => p['role'] != 'owner').map((target) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.person_outline_rounded),
                      title: Text(target['display_name']?.toString() ?? 'Profile'),
                      subtitle: Text((target['pin_enabled'] as int? ?? 0) == 1 ? 'PIN enabled' : 'No PIN set'),
                      trailing: TextButton(onPressed: () => _ownerResetPin(target), child: const Text('Reset PIN')),
                    ),
                  )),
                ],
              ],
            ),
    );
  }
}
