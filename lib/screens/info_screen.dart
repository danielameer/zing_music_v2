import 'package:flutter/material.dart';
import '../database/database_helper.dart'; 

class InfoScreen extends StatelessWidget {
  final String title;
  final String artist;

  const InfoScreen({super.key, required this.title, required this.artist});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4C1D95), Color(0xFF100B1D)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const Spacer(),
              const Icon(Icons.album, size: 200, color: Colors.white24),
              const SizedBox(height: 30),
              Text(title, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
              Text(artist, style: const TextStyle(fontSize: 18, color: Colors.white70)),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B5CF6),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    onPressed: () async {
                      await DatabaseHelper.instance.insertSong(title, artist);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text("$title added to library!")),
                      );
                    },
                    child: const Text("Add to Library", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}