import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../database/database_helper.dart';
import '../main.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController nameController =
      TextEditingController();

  final TextEditingController usernameController =
      TextEditingController();

  final TextEditingController bioController =
      TextEditingController();

  final ImagePicker imagePicker = ImagePicker();

  String? photoPath;

  bool isLoading = true;
  bool isSaving = false;

  int selectedAccentIndex = 0;

  final List<Map<String, dynamic>> accentColors = [
    {
      'name': 'Purple',
      'color': const Color(0xFF9B5DE5),
    },
    {
      'name': 'Blue',
      'color': const Color(0xFF3A86FF),
    },
    {
      'name': 'Teal',
      'color': const Color(0xFF2EC4B6),
    },
    {
      'name': 'Pink',
      'color': const Color(0xFFFF5D8F),
    },
    {
      'name': 'Amber',
      'color': const Color(0xFFFFB703),
    },
  ];

  Color get selectedColor =>
      accentColors[selectedAccentIndex]['color'] as Color;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile =
          await DatabaseHelper.instance.getUserProfile();

      if (profile != null) {
        nameController.text =
            profile['display_name']?.toString() ?? '';

        usernameController.text =
            profile['username']?.toString() ?? '';

        bioController.text =
            profile['bio']?.toString() ?? '';

        photoPath = profile['photo_path']?.toString();

        final savedAccent =
            profile['accent_color']?.toString();

        final index = accentColors.indexWhere(
          (item) => item['name'] == savedAccent,
        );

        if (index != -1) {
          selectedAccentIndex = index;
          accentColorNotifier.value = selectedColor;
        }
      }
    } catch (e) {
      debugPrint('LOAD PROFILE ERROR: $e');
    }

    if (!mounted) return;

    setState(() {
      isLoading = false;
    });
  }

  Future<void> _pickProfilePhoto() async {
    try {
      final XFile? image = await imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );

      if (image == null) return;

      final directory =
          await getApplicationDocumentsDirectory();

      final profileDirectory = Directory(
        '${directory.path}/profile_photos',
      );

      if (!await profileDirectory.exists()) {
        await profileDirectory.create(recursive: true);
      }

      final newPath =
          '${profileDirectory.path}/profile_photo.jpg';

      final savedImage = await File(image.path).copy(newPath);

      if (!mounted) return;

      setState(() {
        photoPath = savedImage.path;
      });
    } catch (e) {
      debugPrint('PICK PHOTO ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to select photo: $e'),
        ),
      );
    }
  }

  Future<void> _saveProfile() async {
    final displayName = nameController.text.trim();
    final username = usernameController.text.trim();
    final bio = bioController.text.trim();

    if (displayName.isEmpty || username.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter your display name and username.',
          ),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final result =
          await DatabaseHelper.instance.updateUserProfile(
        displayName: displayName,
        username: username,
        bio: bio,
        accentColor:
            accentColors[selectedAccentIndex]['name'] as String,
        photoPath: photoPath,
      );

      if (!mounted) return;

      if (result > 0) {
        accentColorNotifier.value = selectedColor;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
          ),
        );

        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to update profile.'),
          ),
        );
      }
    } catch (e) {
      debugPrint('SAVE PROFILE ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving profile: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  Widget _buildPhotoSection() {
    final hasPhoto = photoPath != null &&
        photoPath!.isNotEmpty &&
        File(photoPath!).existsSync();

    return Center(
      child: GestureDetector(
        onTap: _pickProfilePhoto,
        child: Stack(
          children: [
            CircleAvatar(
              radius: 55,
              backgroundColor: selectedColor.withValues(
                alpha: 0.2,
              ),
              backgroundImage: hasPhoto
                  ? FileImage(File(photoPath!))
                  : null,
              child: !hasPhoto
                  ? Icon(
                      Icons.person,
                      size: 55,
                      color: selectedColor,
                    )
                  : null,
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: selectedColor,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt,
                  size: 19,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    int? maxLength,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 9),
        TextField(
          controller: controller,
          maxLines: maxLines,
          maxLength: maxLength,
          style: const TextStyle(
            color: Colors.white,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFF181818),
            counterStyle: const TextStyle(
              color: Colors.white54,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: selectedColor,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAccentChoices() {
    return Wrap(
      spacing: 18,
      runSpacing: 15,
      children: List.generate(
        accentColors.length,
        (index) {
          final color =
              accentColors[index]['color'] as Color;

          final name =
              accentColors[index]['name'] as String;

          final isSelected =
              selectedAccentIndex == index;

          return GestureDetector(
            onTap: () {
              setState(() {
                selectedAccentIndex = index;
              });
            },
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? Colors.white
                          : Colors.transparent,
                      width: 3,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: color.withValues(alpha: 0.5),
                              blurRadius: 12,
                            ),
                          ]
                        : [],
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check,
                          color: Colors.white,
                        )
                      : null,
                ),
                const SizedBox(height: 7),
                Text(
                  name,
                  style: TextStyle(
                    color: isSelected
                        ? color
                        : Colors.white70,
                    fontSize: 12,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    usernameController.dispose();
    bioController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        title: const Text(
          'Edit Profile',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(
          color: Colors.white,
        ),
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPhotoSection(),

                  const SizedBox(height: 12),

                  Center(
                    child: TextButton(
                      onPressed: _pickProfilePhoto,
                      child: Text(
                        'Change Photo',
                        style: TextStyle(
                          color: selectedColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 25),

                  _buildTextField(
                    label: 'Display Name',
                    controller: nameController,
                  ),

                  const SizedBox(height: 20),

                  _buildTextField(
                    label: 'Username',
                    controller: usernameController,
                  ),

                  const SizedBox(height: 20),

                  _buildTextField(
                    label: 'Bio',
                    controller: bioController,
                    maxLines: 4,
                    maxLength: 120,
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Accent Colour',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 17),

                  _buildAccentChoices(),

                  const SizedBox(height: 35),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed:
                          isSaving ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: selectedColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(14),
                        ),
                      ),
                      child: isSaving
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Save Changes',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 25),
                ],
              ),
            ),
    );
  }
}