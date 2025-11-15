import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:google_fonts/google_fonts.dart';

class PlaceRecognitionPage extends StatefulWidget {
  const PlaceRecognitionPage({super.key});

  @override
  State<PlaceRecognitionPage> createState() => _PlaceRecognitionPageState();
}

class _PlaceRecognitionPageState extends State<PlaceRecognitionPage> {
  File? _imageFile;
  String? _label;
  String? _description;
  bool _loading = false;
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _loading = false;
      _label = null;
      _description = null;
      _imageFile = null;
    });
    final pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
      _recognizePlace(_imageFile!);
    }
  }

  Future<void> _recognizePlace(File imageFile) async {
    setState(() {
      _loading = true;
      _label = null;
      _description = null;
    });

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse(
            'https://server2-production-3173.up.railway.app/api/recognize-place'),
      );
      request.files
          .add(await http.MultipartFile.fromPath('image', imageFile.path));

      var response = await request.send();
      if (response.statusCode == 200) {
        var respStr = await response.stream.bytesToString();
        var jsonResp = json.decode(respStr);

        setState(() {
          _label = _cleanJsonString(
              jsonResp['label']?.toString() ?? 'Famous Landmark');
          _description = _cleanJsonString(jsonResp['description']?.toString() ??
              'No description available');
        });
      } else {
        setState(() {
          _label = 'Recognition Error';
          _description = 'Failed to recognize place. Please try again.';
        });
      }
    } catch (e) {
      setState(() {
        _label = 'Connection Error';
        _description = 'An error occurred. Please check your connection.';
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  String _cleanJsonString(String? input) {
    if (input == null) return '';
    return input
        .replaceAll('{', '')
        .replaceAll('}', '')
        .replaceAll('"', '')
        .replaceAll('\\n', '\n')
        .trim();
  }

  Widget _buildResult() {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF54786A)),
              ),
              const SizedBox(height: 20),
              Text(
                'Identifying place...',
                style: GoogleFonts.cairo(
                  color: const Color(0xFF624B1D),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_label == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'Take or select a photo of an Egyptian landmark',
          style: GoogleFonts.cairo(
            color: const Color(0xFF624B1D).withOpacity(0.7),
            fontSize: 16,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (_imageFile != null)
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                _imageFile!,
                height: 220,
                fit: BoxFit.cover,
              ),
            ),
          ),
        const SizedBox(height: 24),

        // Beautiful Title Display
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFEFCF83).withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFAA5725),
              width: 2,
            ),
          ),
          child: Text(
            _label!,
            style: GoogleFonts.playfairDisplay(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFAA5725),
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 24),

        // Beautiful Description Display
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.8),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.3),
                spreadRadius: 1,
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'About this place:',
                style: GoogleFonts.cairo(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF54786A),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _description!,
                style: GoogleFonts.cairo(
                  fontSize: 16,
                  color: const Color(0xFF624B1D),
                  height: 1.6,
                ),
                textAlign: TextAlign.justify,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Place Recognition',
          style: GoogleFonts.cairo(
            color: const Color(0xFFEFCF83),
            fontWeight: FontWeight.bold,
          ),
        ),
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
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    icon: const Icon(Icons.camera_alt),
                    label: Text(
                      'Camera',
                      style: GoogleFonts.cairo(),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF54786A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => _pickImage(ImageSource.camera),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.photo_library),
                    label: Text(
                      'Gallery',
                      style: GoogleFonts.cairo(),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFAA5725),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => _pickImage(ImageSource.gallery),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Expanded(
                child: SingleChildScrollView(
                  child: _buildResult(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
