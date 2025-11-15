import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'TranslateArabicTextPage.dart';
import 'price_check_page.dart';
import 'place_recognition_page.dart';
import 'background_speech_recognition_page.dart'; // New combined page
import 'ble_provisioning_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Explore Egypt',
            style: GoogleFonts.cairo(
              color: const Color(0xFFEFCF83),
              fontWeight: FontWeight.bold,
            )),
        backgroundColor: const Color(0xFF54786A),
        elevation: 4,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(16),
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFF8F4E8),
              Color(0xFFDED19D),
            ],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildFeatureCard(
                  context,
                  icon: Icons.translate,
                  color: const Color(0xFF54786A),
                  title: 'Translate Arabic Text',
                  description: 'Translate text from images or input.',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              const TranslateArabicTextPage()),
                    );
                  },
                ),
                _buildFeatureCard(
                  context,
                  icon: Icons.monetization_on,
                  color: const Color(0xFFAA5725),
                  title: 'Price Check',
                  description: 'Check market prices of items.',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const PriceCheckPage()),
                    );
                  },
                ),
                _buildFeatureCard(
                  context,
                  icon: Icons.place,
                  color: const Color(0xFF624B1D),
                  title: 'Place Recognition',
                  description: 'Recognize historical places from photos.',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const PlaceRecognitionPage()),
                    );
                  },
                ),
                _buildFeatureCard(
                  context,
                  icon: Icons.record_voice_over,
                  color: Colors.purpleAccent,
                  title: 'Background Speech Recognition',
                  description:
                      'Continuous speech recognition with background music',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              const BackgroundSpeechRecognitionPage()),
                    );
                  },
                ),
                _buildFeatureCard(
                  context,
                  icon: Icons.bluetooth,
                  color: const Color(0xFF1976D2),
                  title: 'BLE Provisioning',
                  description: 'Scan and send Wi‑Fi credentials to ESP32',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BLEProvisioningPage(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureCard(BuildContext context,
      {required IconData icon,
      required Color color,
      required String title,
      required String description,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 30,
                  color: color,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.cairo(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF624B1D),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        color: const Color(0xFF624B1D).withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: Color(0xFF54786A),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
