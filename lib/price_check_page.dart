import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_tts/flutter_tts.dart';

class PriceCheckPage extends StatefulWidget {
  const PriceCheckPage({super.key});

  @override
  _PriceCheckPageState createState() => _PriceCheckPageState();
}

class _PriceCheckPageState extends State<PriceCheckPage> {
  File? _imageFile;
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _textController = TextEditingController();
  bool _loading = false;
  Map<String, dynamic>? _textResult;
  Map<String, dynamic>? _imageResult;

  // TTS for spoken feedback
  final FlutterTts _tts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.awaitSpeakCompletion(true);
  }

  Future<void> _speak(String text) async {
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {}
  }

  Future<void> _checkPriceByText() async {
    if (_textController.text.isEmpty) return;

    setState(() {
      _loading = true;
      _textResult = null;
      _imageResult = null;
    });

    try {
      final response = await http.post(
        Uri.parse(
            'https://server2-production-3173.up.railway.app/api/check-price-txt'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'label': _textController.text}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _textResult = data;
        });
        // Speak out min/max if available
        final result = data['result'];
        if (result != null && result['found'] == true) {
          final label = (result['label'] ?? 'product').toString();
          final minVal =
              (result['min_price'] ?? result['min'] ?? '').toString();
          final maxVal =
              (result['max_price'] ?? result['max'] ?? '').toString();
          if (minVal.isNotEmpty && maxVal.isNotEmpty) {
            _speak(
                "it's $label, the minimum price for it is $minVal, and the maximum is $maxVal");
          }
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to check price. Please try again.'),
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

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _loading = false;
      _textResult = null;
      _imageResult = null;
      _imageFile = null;
    });

    final pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
      _checkPriceByImage(_imageFile!);
    }
  }

  Future<void> _checkPriceByImage(File imageFile) async {
    setState(() {
      _loading = true;
      _textResult = null;
      _imageResult = null;
    });

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse(
            'https://server2-production-3173.up.railway.app/api/check-price-img'),
      );
      request.files
          .add(await http.MultipartFile.fromPath('image', imageFile.path));

      var response = await request.send();
      if (response.statusCode == 200) {
        var respStr = await response.stream.bytesToString();
        final decoded = jsonDecode(respStr);
        setState(() {
          _imageResult = decoded;
        });
        final result = decoded['result'];
        if (result != null && result['detected'] == true) {
          final label = (result['label'] ?? 'product').toString();
          final minVal = (result['min'] ?? '').toString();
          final maxVal = (result['max'] ?? '').toString();
          if (minVal.isNotEmpty && maxVal.isNotEmpty) {
            _speak(
                "it's $label, the minimum price for it is $minVal, and the maximum is $maxVal");
          }
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to check price. Please try again.'),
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

  Widget _buildTextResult() {
    if (_textResult == null) return const SizedBox.shrink();

    final result = _textResult!['result'];
    if (result == null || !result['found']) {
      return Card(
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Product not found in our database',
            style: GoogleFonts.cairo(
              fontSize: 16,
              color: const Color(0xFF624B1D),
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.shopping_basket, color: Color(0xFF54786A)),
                const SizedBox(width: 8),
                Text(
                  'Product Details',
                  style: GoogleFonts.cairo(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF624B1D),
                  ),
                ),
              ],
            ),
            const Divider(color: Color(0xFFDED19D)),
            const SizedBox(height: 12),
            _buildDetailRow('Product:', result['label']),
            _buildDetailRow('Minimum Price:', '${result['min_price']} EGP'),
            _buildDetailRow('Maximum Price:', '${result['max_price']} EGP'),
          ],
        ),
      ),
    );
  }

  Widget _buildImageResult() {
    if (_imageResult == null) return const SizedBox.shrink();

    final result = _imageResult!['result'];
    if (result == null || !result['detected']) {
      return Card(
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Product not detected in the image',
            style: GoogleFonts.cairo(
              fontSize: 16,
              color: const Color(0xFF624B1D),
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.shopping_basket, color: Color(0xFF54786A)),
                const SizedBox(width: 8),
                Text(
                  'Product Details',
                  style: GoogleFonts.cairo(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF624B1D),
                  ),
                ),
              ],
            ),
            const Divider(color: Color(0xFFDED19D)),
            const SizedBox(height: 12),
            _buildDetailRow('Product:', result['label']),
            _buildDetailRow(
                'In Database:', result['in_database'] ? 'Yes' : 'No'),
            _buildDetailRow('Confidence:',
                '${(result['confidence'] * 100).toStringAsFixed(1)}%'),
            _buildDetailRow('Minimum Price:', '${result['min']} EGP'),
            _buildDetailRow('Maximum Price:', '${result['max']} EGP'),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF624B1D),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: GoogleFonts.cairo(
                fontSize: 16,
                color: const Color(0xFF624B1D),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Price Check',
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
                          'Search by Product Name',
                          style: GoogleFonts.cairo(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF624B1D),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _textController,
                          decoration: InputDecoration(
                            hintText: 'Enter product name...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.search,
                                  color: Color(0xFF54786A)),
                              onPressed: _checkPriceByText,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                          ),
                          style: GoogleFonts.cairo(),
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
                            horizontal: 20, vertical: 12),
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
                            horizontal: 20, vertical: 12),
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
                      child: Image.file(_imageFile!,
                          height: 220, fit: BoxFit.cover),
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
                            'Checking prices...',
                            style: GoogleFonts.cairo(
                              color: const Color(0xFF624B1D),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_textResult != null) _buildTextResult(),
                if (_imageResult != null) _buildImageResult(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
