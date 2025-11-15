import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_tts/flutter_tts.dart';
import 'dart:typed_data';
import 'package:http_parser/http_parser.dart';

class _HistoricalResult {
  final String label;
  final String description;
  final DateTime time;
  final Uint8List imageBytes; // snapshot used for the request
  _HistoricalResult({
    required this.label,
    required this.description,
    required this.time,
    required this.imageBytes,
  });
}

class _PriceResult {
  final String label;
  final String minPrice;
  final String maxPrice;
  final DateTime time;
  final Uint8List imageBytes; // snapshot used for the request
  _PriceResult({
    required this.label,
    required this.minPrice,
    required this.maxPrice,
    required this.time,
    required this.imageBytes,
  });
}

class BackgroundSpeechRecognitionPage extends StatefulWidget {
  const BackgroundSpeechRecognitionPage({super.key});

  @override
  _BackgroundSpeechRecognitionPageState createState() =>
      _BackgroundSpeechRecognitionPageState();
}

class _BackgroundSpeechRecognitionPageState
    extends State<BackgroundSpeechRecognitionPage> {
  // Initialize immediately to avoid LateInitializationError when permission is denied
  late final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _isInitializing = true;
  bool _speechAvailable = false;
  String _currentText = 'Initializing...';
  final StringBuffer _fullText = StringBuffer();
  double _soundLevel = 0.0;
  int _successfulDetections = 0;
  DateTime? _lastSpeechTime;
  bool _isDisposed = false;
  int _restartCount = 0;
  DateTime? _lastRestartTime;

  // Wake-word and commands state
  // Wake word: say "momo" to activate command mode
  final RegExp _wakeRegex = RegExp(r'\bmomo\b', caseSensitive: false);
  bool _awaitingCommand = false; // True after wake word until next final result
  final List<String> _commands = <String>[]; // Captured commands

  // ESP camera snapshot state
  Uint8List? _lastSnapshot;
  DateTime? _lastSnapshotTime;
  bool _isCapturing = false;

  // AI request/response state
  bool _isSending = false;
  String? _lastAiMode;
  String? _lastAiStatus;
  String? _lastAiRequestId;
  String? _lastAiError;

  // Historical mode results
  final List<_HistoricalResult> _historyResults = <_HistoricalResult>[];
  bool _isRunningHistorical = false;

  // Price assistant results
  final List<_PriceResult> _priceResults = <_PriceResult>[];
  bool _isRunningPrice = false;

  // Text-to-Speech and confirmation flow
  final FlutterTts _tts = FlutterTts();
  bool _awaitingConfirmation = false; // Waiting for yes/no after not-confident
  String? _pendingMode; // Mode we asked user to confirm

  @override
  void initState() {
    super.initState();
    _isDisposed = false;
    _initServices();
    _loadSavedText();
    _initTts();
  }

  void _initServices() async {
    await _initSpeechRecognition();
  }

  Future<void> _initSpeechRecognition() async {
    var status = await Permission.microphone.status;
    if (!status.isGranted) {
      status = await Permission.microphone.request();
    }

    if (status.isGranted) {
      bool available = await _speech.initialize(
        onStatus: (val) {
          print('onStatus: $val');
          if (_isDisposed) return;

          if ((val == 'notListening' || val == 'done') && _isListening) {
            // Only restart if we're supposed to be listening
            _scheduleRestart();
          }
        },
        onError: (val) {
          print('onError: $val');
          if (_isDisposed) return;
          if (_isListening) {
            _scheduleRestart();
          }
        },
      );

      if (_isDisposed) return;
      _safeSetState(() {
        _speechAvailable = available;
        _currentText = available
            ? 'Ready to start listening'
            : 'Speech recognition not available';
        _isInitializing = false;
      });
    } else {
      if (_isDisposed) return;
      _safeSetState(() {
        _speechAvailable = false;
        _currentText = 'Microphone permission denied';
        _isInitializing = false;
      });
    }
  }

  Future<void> _loadSavedText() async {
    final prefs = await SharedPreferences.getInstance();
    String savedText = prefs.getString('recognized_text') ?? '';
    if (savedText.isNotEmpty && !_isDisposed) {
      _safeSetState(() {
        _fullText.write(savedText);
      });
    }
  }

  Future<void> _saveText() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('recognized_text', _fullText.toString());
  }

  // Initialize TTS engine
  Future<void> _initTts() async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.awaitSpeakCompletion(true);
  }

  // Speak a phrase and resume listening afterwards (if active)
  Future<void> _speak(String text, {bool resumeListening = true}) async {
    if (_isDisposed) return;
    try {
      // Stop recognition to avoid capturing TTS output
      _speech.stop();
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      // Ignore TTS errors in this simple flow
    } finally {
      if (_isDisposed) return;
      if (resumeListening && _isListening) {
        Future.delayed(const Duration(milliseconds: 200), () {
          if (_isListening && !_isDisposed) {
            _startListening();
          }
        });
      }
    }
  }

  // Capture snapshot from ESP32-CAM silently (no TTS, no UI)
  Future<void> _captureSnapshotFromEsp() async {
    if (_isCapturing) return; // prevent rapid double calls
    _isCapturing = true;
    const String snapshotUrl = 'http://192.168.1.8/capture';

    try {
      // Stop listening briefly to avoid capturing noise
      _speech.stop();

      final resp = await http
          .get(Uri.parse(snapshotUrl))
          .timeout(const Duration(seconds: 6));

      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        // Snapshot fetched successfully; no UI or TTS needed
      }
    } catch (_) {
      // Ignore errors silently
    } finally {
      _isCapturing = false;
      // Resume listening if still active
      if (_isListening && !_isDisposed) {
        Future.delayed(const Duration(milliseconds: 150), _startListening);
      }
    }
  }

  // Handle AI response to drive TTS + confirmation flow
  Future<void> _handleAiResponse() async {
    final mode = (_lastAiMode ?? '').trim();
    final status = (_lastAiStatus ?? '').trim().toLowerCase();

    final lowerMode = mode.toLowerCase();
    if (mode.isEmpty || lowerMode.contains('unknown')) {
      _awaitingConfirmation = false;
      _pendingMode = null;
      await _speak("sorry I didn't hear you, would you please ask again");
      _awaitingCommand = true; // listen for a new command directly
      return;
    }

    if (status == 'confident') {
      await _speak('activating $mode');
      _awaitingConfirmation = false;
      _pendingMode = null;

      // Mode activation hooks
      if (lowerMode.contains('historical')) {
        _runHistoricalMode();
      } else if (lowerMode.contains('price')) {
        _runPriceAssistantMode();
      }
    } else if (status == 'not confident') {
      _pendingMode = mode;
      _awaitingConfirmation = true;
      await _speak(
        "sorry, I think I didn't hear you well, do you need the $mode",
      );
    }
  }

  // Send captured command to AI server and store the latest response
  Future<void> _sendCommandToAi(String command) async {
    if (_isDisposed) return;
    _safeSetState(() {
      _isSending = true;
      _lastAiError = null;
      _lastAiMode = null;
      _lastAiStatus = null;
      _lastAiRequestId = null;
    });

    try {
      final uri = Uri.parse(
          'https://server2-production-3173.up.railway.app/api/ai_req');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'speech': command}),
          )
          .timeout(const Duration(seconds: 15));

      if (_isDisposed) return;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        _safeSetState(() {
          _lastAiMode = data['mode']?.toString();
          _lastAiStatus = data['status']?.toString();
          _lastAiRequestId = data['request_id']?.toString();
        });

        // Drive TTS & confirmation flow based on AI response
        await _handleAiResponse();
      } else {
        _safeSetState(() {
          _lastAiError = 'HTTP ${response.statusCode}: ${response.body}';
        });
      }
    } catch (e) {
      if (_isDisposed) return;
      _safeSetState(() {
        _lastAiError = e.toString();
      });
    } finally {
      if (_isDisposed) return;
      _safeSetState(() {
        _isSending = false;
      });
    }
  }

  void _scheduleRestart() {
    if (!_isListening || _isDisposed) return;

    _restartCount++;
    _lastRestartTime = DateTime.now();

    print('Scheduling restart #$_restartCount');

    // Stop current session immediately
    _speech.stop();

    // Restart after a very short delay
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_isListening && !_isDisposed) {
        _startListening();
      }
    });
  }

  void _startListening() {
    if (_isDisposed || !_isListening) return;

    _speech.listen(
      onResult: (val) {
        if (_isDisposed) return;

        final String spoken = val.recognizedWords.trim();

        // Wake word detection and command capture
        if (spoken.isNotEmpty) {
          // If we just heard the wake word, arm for command
          if (_wakeRegex.hasMatch(spoken)) {
            _awaitingCommand = true;
            // Immediately capture a snapshot from ESP cam
            _captureSnapshotFromEsp();
          }

          // If we are awaiting a confirmation (after not-confident)
          if (_awaitingConfirmation && val.finalResult) {
            final String response = spoken.toLowerCase();

            // Recognize simple yes/no
            final bool saidYes =
                RegExp(r'\b(yes|yeah|yep|sure|ok)\b').hasMatch(response);
            final bool saidNo = RegExp(r'\b(no|nope|nah)\b').hasMatch(response);

            if (saidYes && _pendingMode != null) {
              // Confirmed the suggested mode
              _awaitingConfirmation = false;
              final modeToActivate = _pendingMode!;
              _pendingMode = null;
              // Speak and then activate the mode
              _speak('activating $modeToActivate');
              final lm = modeToActivate.toLowerCase();
              if (lm.contains('historical')) {
                _runHistoricalMode();
              } else if (lm.contains('price')) {
                _runPriceAssistantMode();
              }
            } else if (saidNo) {
              // User said no: expect a new command possibly in same phrase
              _awaitingConfirmation = false;
              final String remainder = response
                  .replaceAll(
                      RegExp(r'\b(yes|yeah|yep|sure|ok|no|nope|nah)\b'), '')
                  .trim();

              if (remainder.isEmpty) {
                // Ask them to say a new command
                _awaitingCommand = true;
                _pendingMode = null;
                _speak('okay, please say your command');
              } else {
                // Treat remainder as a new command
                _pendingMode = null;
                _commands.add(remainder);
                _sendCommandToAi(remainder);
              }
            } else {
              // Not clear; ask again briefly
              _speak('please say yes or no, or say your command');
            }
          }

          // If we're awaiting a command and this is a final phrase, capture it
          if (_awaitingCommand && val.finalResult) {
            // Remove the wake word from the phrase if present
            final String command = spoken.replaceAll(_wakeRegex, '').trim();
            if (command.isNotEmpty) {
              _commands.add(command);
              // Send to AI backend
              _sendCommandToAi(command);
            }
            _awaitingCommand = false;
          }
        }

        _safeSetState(() {
          _currentText = spoken;
          if (val.finalResult) {
            _fullText.write('$spoken\n');
            _saveText();
          }
          _successfulDetections++;
          _lastSpeechTime = DateTime.now();
        });

        if (spoken.isNotEmpty) {
          print('Detected: $spoken');
        }
      },
      listenFor: const Duration(seconds: 600), // Longer listening period
      partialResults: true,
      cancelOnError: false,
      listenMode: stt.ListenMode.dictation,
      onSoundLevelChange: (level) {
        if (_isDisposed) return;
        _safeSetState(() {
          _soundLevel = level;
        });
      },
      // Add these parameters to prevent premature stopping
      pauseFor: const Duration(seconds: 10), // Longer pause before stopping
    );
  }

  void _toggleListening() {
    if (!_isListening) {
      // Start listening
      _safeSetState(() {
        _isListening = true;
        _successfulDetections = 0;
        _restartCount = 0;
        _lastSpeechTime = DateTime.now();
        _currentText = 'Listening continuously...';
      });
      _startListening();
    } else {
      // Stop listening
      _safeSetState(() {
        _isListening = false;
        _soundLevel = 0.0;
        _currentText = 'Stopped listening';
      });
      _speech.stop();
    }
  }

  // Price assistant mode: capture image -> call API -> TTS min/max
  Future<void> _runPriceAssistantMode() async {
    if (_isRunningPrice) return;
    _isRunningPrice = true;
    try {
      // Capture image from ESP like historical mode
      final imgBytes = await _fetchEspSnapshotBytes();
      if (imgBytes == null || imgBytes.isEmpty) {
        await _speak('could not capture a photo for price assistant');
        return;
      }

      // Send to price-check image API
      final result = await _sendPriceImageRequest(imgBytes);
      if (result == null) {
        await _speak('failed to detect product or get prices');
        return;
      }

      // Speak out the label and min/max
      final label = result['label']?.toString() ?? 'product';
      final minVal = result['min']?.toString() ?? 'unknown';
      final maxVal = result['max']?.toString() ?? 'unknown';

      // Save to UI list
      _safeSetState(() {
        _priceResults.insert(
          0,
          _PriceResult(
            label: label,
            minPrice: minVal,
            maxPrice: maxVal,
            time: DateTime.now(),
            imageBytes: imgBytes,
          ),
        );
      });

      await _speak(
          "it's $label, the minimum price for it is $minVal, and the maximum is $maxVal");
    } catch (_) {
      await _speak('something went wrong with price assistant');
    } finally {
      _isRunningPrice = false;
    }
  }

  Future<Map<String, dynamic>?> _sendPriceImageRequest(
      Uint8List imageBytes) async {
    try {
      final uri = Uri.parse(
          'https://server2-production-3173.up.railway.app/api/check-price-img');
      final request = http.MultipartRequest('POST', uri);
      final multipartFile = http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: 'capture.jpg',
        contentType: MediaType('image', 'jpeg'),
      );
      request.files.add(multipartFile);

      final streamed = await request.send();
      if (streamed.statusCode == 200) {
        final respStr = await streamed.stream.bytesToString();
        final data = jsonDecode(respStr) as Map<String, dynamic>;
        // Expecting { result: { label, min, max, detected, ... } }
        final result = data['result'];
        if (result is Map<String, dynamic> && (result['detected'] == true)) {
          return result;
        }
      }
    } catch (_) {}
    return null;
  }

  // Historical mode pipeline: snapshot -> multipart request -> UI list + TTS
  Future<void> _runHistoricalMode() async {
    if (_isRunningHistorical) return;
    _isRunningHistorical = true;

    try {
      // 1) Fetch image from ESP
      final imgBytes = await _fetchEspSnapshotBytes();
      if (imgBytes == null || imgBytes.isEmpty) {
        await _speak('could not capture a photo for historical mode');
        return;
      }

      // 2) Send to recognize-place API (same as PlaceRecognitionPage)
      final result = await _sendHistoricalRequest(imgBytes);
      if (result == null) {
        await _speak('failed to recognize the place');
        return;
      }

      // 3) Update list and speak summary
      _safeSetState(() {
        _historyResults.insert(0, result);
      });

      await _tts.stop();
      await _tts
          .speak('you are looking for ${result.label}. ${result.description}');
    } finally {
      _isRunningHistorical = false;
    }
  }

  Future<Uint8List?> _fetchEspSnapshotBytes() async {
    try {
      // Temporarily stop listening to avoid noise pickup
      _speech.stop();
      final resp = await http
          .get(Uri.parse('http://192.168.1.8/capture'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        return resp.bodyBytes;
      }
    } catch (_) {
    } finally {
      if (_isListening && !_isDisposed) {
        Future.delayed(const Duration(milliseconds: 150), _startListening);
      }
    }
    return null;
  }

  Future<_HistoricalResult?> _sendHistoricalRequest(
      Uint8List imageBytes) async {
    try {
      final uri = Uri.parse(
          'https://server2-production-3173.up.railway.app/api/recognize-place');
      final request = http.MultipartRequest('POST', uri);

      // Create a multipart file from bytes instead of file path
      final multipartFile = http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: 'capture.jpg',
        contentType: MediaType('image', 'jpeg'),
      );
      request.files.add(multipartFile);

      final streamed = await request.send();
      if (streamed.statusCode == 200) {
        final respStr = await streamed.stream.bytesToString();
        final data = jsonDecode(respStr) as Map<String, dynamic>;
        final label =
            _cleanJsonString(data['label']?.toString() ?? 'Famous Landmark');
        final description = _cleanJsonString(
            data['description']?.toString() ?? 'No description available');
        return _HistoricalResult(
          label: label,
          description: description,
          time: DateTime.now(),
          imageBytes: imageBytes,
        );
      }
    } catch (_) {}
    return null;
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

  void _clearText() {
    if (_isDisposed) return;
    _safeSetState(() {
      _fullText.clear();
    });
    _saveText();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _speech.stop();
    _tts.stop();
    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (!_isDisposed && mounted) {
      setState(fn);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Continuous Speech Recognition'),
        backgroundColor: Colors.purple,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: _clearText,
            tooltip: 'Clear all text',
          ),
          IconButton(
            icon: const Icon(Icons.info),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Session Info'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Detections: $_successfulDetections'),
                      Text('Restarts: $_restartCount'),
                      if (_lastSpeechTime != null)
                        Text(
                            'Last speech: ${DateTime.now().difference(_lastSpeechTime!).inSeconds}s ago'),
                      if (_lastRestartTime != null)
                        Text(
                            'Last restart: ${DateTime.now().difference(_lastRestartTime!).inSeconds}s ago'),
                      Text('Current level: ${_soundLevel.toStringAsFixed(1)}%'),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('OK'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: _isInitializing
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Control Panel
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.grey[100],
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      ElevatedButton(
                        onPressed: _toggleListening,
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              _isListening ? Colors.red : Colors.green,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(_isListening
                            ? 'Stop Listening'
                            : 'Start Continuous Listening'),
                      ),
                    ],
                  ),
                ),

                // Status indicators + AI panel (scrollable to avoid overflow)
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        if (_isListening) _buildSoundLevelIndicator(),
                        if (_isListening) _buildStatusInfo(),

                        // Current detection + AI response panel
                        Container(
                          padding: const EdgeInsets.all(16),
                          color: Colors.yellow[50],
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _currentText,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _awaitingCommand
                                    ? 'Say your command (wake word heard: momo)'
                                    : 'Say "momo" to activate command mode',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: _awaitingCommand
                                      ? Colors.green
                                      : Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border:
                                      Border.all(color: Colors.amber.shade200),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.smart_toy,
                                            color: Colors.amber),
                                        const SizedBox(width: 8),
                                        const Text(
                                          'AI Assistant',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16),
                                        ),
                                        const Spacer(),
                                        if (_isSending)
                                          const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    if (_lastAiError != null) ...[
                                      Text(
                                        'Error: $_lastAiError',
                                        style:
                                            const TextStyle(color: Colors.red),
                                      ),
                                    ] else if (_lastAiMode != null ||
                                        _lastAiStatus != null) ...[
                                      Text('Mode: ${_lastAiMode ?? "-"}'),
                                      Text('Status: ${_lastAiStatus ?? "-"}'),
                                      if (_lastAiRequestId != null)
                                        Text('Request ID: $_lastAiRequestId',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.black54)),
                                    ] else ...[
                                      const Text('No AI response yet'),
                                    ]
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Historical mode results list (top)
                if (_historyResults.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    alignment: Alignment.centerLeft,
                    child: const Text(
                      'Historical Mode Results',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                if (_historyResults.isNotEmpty)
                  SizedBox(
                    height: 160,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _historyResults.length,
                      itemBuilder: (context, index) {
                        final item = _historyResults[index];
                        return Container(
                          width: 320,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: Colors.amber.shade200),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(
                                  item.imageBytes,
                                  width: 100,
                                  height: 100,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Expanded(
                                      child: SingleChildScrollView(
                                        child: Text(
                                          item.description,
                                          style: const TextStyle(
                                              fontSize: 13, height: 1.3),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'at ${item.time.toLocal()}',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                // Price assistant results list (top, like historical)
                if (_priceResults.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    alignment: Alignment.centerLeft,
                    child: const Text(
                      'Price Assistant Results',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                if (_priceResults.isNotEmpty)
                  SizedBox(
                    height: 160,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _priceResults.length,
                      itemBuilder: (context, index) {
                        final item = _priceResults[index];
                        return Container(
                          width: 320,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: Colors.amber.shade200),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(
                                  item.imageBytes,
                                  width: 100,
                                  height: 100,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Min: ${item.minPrice}  |  Max: ${item.maxPrice}',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    const Spacer(),
                                    Text(
                                      'at ${item.time.toLocal()}',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                // Transcript
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        _fullText.toString(),
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSoundLevelIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          const Text('Mic Level: '),
          Expanded(
            child: LinearProgressIndicator(
              value: _soundLevel / 100,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(
                _soundLevel > 1 ? Colors.green : Colors.red,
              ),
            ),
          ),
          Text(' ${_soundLevel.toStringAsFixed(1)}%'),
        ],
      ),
    );
  }

  Widget _buildStatusInfo() {
    return Container(
      padding: const EdgeInsets.all(8),
      color: Colors.blue[50],
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Text('Detections: $_successfulDetections'),
          Text('Restarts: $_restartCount'),
          if (_lastSpeechTime != null)
            Text(
                'Active: ${DateTime.now().difference(_lastSpeechTime!).inSeconds}s'),
        ],
      ),
    );
  }
}
