import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:google_fonts/google_fonts.dart';

class TranslateArabicTextPage extends StatefulWidget {
  const TranslateArabicTextPage({super.key});

  @override
  State<TranslateArabicTextPage> createState() =>
      _TranslateArabicTextPageState();
}

class _TranslateArabicTextPageState extends State<TranslateArabicTextPage> {
  File? _imageFile;
  String? _arabicText;
  String? _englishTranslation;
  bool _loading = false;
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _textController = TextEditingController();

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _loading = false;
      _arabicText = null;
      _englishTranslation = null;
      _imageFile = null;
    });
    final pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
      _translateImage(_imageFile!);
    }
  }

  Future<void> _translateText(String text) async {
    if (text.isEmpty) return;

    setState(() {
      _loading = true;
      _arabicText = null;
      _englishTranslation = null;
    });

    try {
      final response = await http.post(
        Uri.parse(
            'https://server2-production-3173.up.railway.app/api/translate'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'arabic_text': text}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _arabicText = data['arabic_text'];
          _englishTranslation = data['english_translation'];
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Translation failed. Please try again.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFFAA5725),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Network error. Please check your connection.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFAA5725),
        ),
      );
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _translateImage(File imageFile) async {
    setState(() {
      _loading = true;
      _arabicText = null;
      _englishTranslation = null;
    });

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse(
            'https://server2-production-3f9a.up.railway.app/api/translate'),
      );
      request.files
          .add(await http.MultipartFile.fromPath('file', imageFile.path));
      var response = await request.send();

      if (response.statusCode == 200) {
        var respStr = await response.stream.bytesToString();
        var jsonResp = json.decode(respStr);
        setState(() {
          _arabicText = jsonResp['arabic_text'];
          _englishTranslation = jsonResp['english_translation'];
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image translation failed. Please try again.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFFAA5725),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Network error. Please check your connection.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFAA5725),
        ),
      );
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Arabic Translator',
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
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Text(
                          'Enter Arabic Text',
                          style: GoogleFonts.cairo(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF624B1D),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _textController,
                          maxLines: 3,
                          style: GoogleFonts.cairo(),
                          decoration: InputDecoration(
                            hintText: 'Type Arabic text here...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.send,
                                  color: Color(0xFF54786A)),
                              onPressed: () =>
                                  _translateText(_textController.text),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: Text(
                    'OR',
                    style: GoogleFonts.cairo(
                      fontSize: 16,
                      color: const Color(0xFF624B1D),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.camera_alt),
                      label: Text('Camera', style: GoogleFonts.cairo()),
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
                      label: Text('Gallery', style: GoogleFonts.cairo()),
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
                const SizedBox(height: 20),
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
                if (_loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32.0),
                    child: Center(
                      child: Column(
                        children: [
                          const CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Color(0xFF54786A)),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Translating...',
                            style: GoogleFonts.cairo(
                              color: const Color(0xFF624B1D),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_arabicText != null && !_loading)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      Text(
                        'Arabic Text:',
                        style: GoogleFonts.cairo(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF624B1D),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            _arabicText!,
                            style: GoogleFonts.cairo(fontSize: 18),
                            textDirection: TextDirection.rtl,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'English Translation:',
                        style: GoogleFonts.cairo(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF624B1D),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            _englishTranslation!,
                            style: GoogleFonts.cairo(fontSize: 18),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
