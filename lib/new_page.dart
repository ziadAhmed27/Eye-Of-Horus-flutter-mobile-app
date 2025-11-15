
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class NewPage extends StatelessWidget {
  const NewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final player = AudioPlayer();

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Page'),
      ),
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            try {
              await player.setUrl(
                  'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3'); // Example audio URL
              await player.play();
              print('Music started');
            } catch (e) {
              print('Error playing music: $e');
            }
          },
          child: const Text('Play Music'),
        ),
      ),
    );
  }
}
