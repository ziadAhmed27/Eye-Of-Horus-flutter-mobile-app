import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';

class SpeechRecognitionPage extends StatefulWidget {
  const SpeechRecognitionPage({super.key});

  @override
  _SpeechRecognitionPageState createState() => _SpeechRecognitionPageState();
}

class _SpeechRecognitionPageState extends State<SpeechRecognitionPage> {
  // Initialize immediately to avoid LateInitializationError when permission is denied
  late final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _isInitializing = true;
  bool _speechAvailable = false;
  String _text = 'Initializing speech recognition...';
  final StringBuffer _fullText = StringBuffer();
  double _soundLevel = 0.0;
  int _successfulDetections = 0;
  DateTime? _lastSpeechTime;

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  void _initSpeech() async {
    var status = await Permission.microphone.status;
    if (!status.isGranted) {
      status = await Permission.microphone.request();
    }

    if (status.isGranted) {
      bool available = await _speech.initialize(
        onStatus: (val) {
          print('onStatus: $val');

          // If it stops listening but we're still in listening mode, restart it
          if ((val == 'notListening' || val == 'done') && _isListening) {
            print('Restarting listening session...');
            _restartListening();
          }
        },
        onError: (val) {
          print('onError: $val');
          // Don't stop on error - just try to restart
          if (_isListening) {
            _restartListening();
          }
        },
      );

      setState(() {
        _speechAvailable = available;
        _isInitializing = false;
        _text = available
            ? 'Press the button and start speaking'
            : 'Speech recognition not available';
      });
    } else {
      setState(() {
        _isInitializing = false;
        _speechAvailable = false;
        _text = 'Microphone permission denied';
      });
    }
  }

  void _restartListening() {
    if (_isListening) {
      _speech.stop();
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_isListening && _speechAvailable) {
          _startListening();
        }
      });
    }
  }

  void _startListening() {
    _speech.listen(
      onResult: (val) {
        setState(() {
          _text = val.recognizedWords;
          if (val.finalResult) {
            _fullText.write('${val.recognizedWords} ');
          }
          _successfulDetections++;
          _lastSpeechTime = DateTime.now();
        });

        // If we got a result, the microphone is working despite low levels
        print('Successfully detected speech: ${val.recognizedWords}');
      },
      listenFor:
          const Duration(seconds: 30), // Shorter periods to avoid timeouts
      partialResults: true,
      cancelOnError: false, // Don't cancel on error
      listenMode: stt.ListenMode.dictation,
      onSoundLevelChange: (level) {
        setState(() {
          _soundLevel = level;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Speech Recognition - Low Volume Mode'),
      ),
      floatingActionButton: _buildFloatingActionButton(),
      body: Column(
        children: [
          if (_isListening) _buildSoundLevelIndicator(),
          if (_isListening) _buildStatusInfo(),
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                padding: const EdgeInsets.all(20.0),
                child: Text(
                  _isListening ? _text : _fullText.toString(),
                  style: TextStyle(
                    fontSize: 18,
                    color: _isListening ? Colors.green : Colors.black,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingActionButton() {
    if (_isInitializing) {
      return const FloatingActionButton(
        onPressed: null,
        backgroundColor: Colors.grey,
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
        ),
      );
    } else {
      return FloatingActionButton(
        onPressed: _listen,
        backgroundColor: _isListening ? Colors.red : Colors.blue,
        child: Icon(_isListening ? Icons.mic : Icons.mic_none),
      );
    }
  }

  Widget _buildSoundLevelIndicator() {
    return Container(
      height: 40,
      margin: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: LinearProgressIndicator(
              value: _soundLevel / 100,
              backgroundColor: Colors.transparent,
              valueColor: AlwaysStoppedAnimation<Color>(
                _soundLevel > 5 ? Colors.orange : Colors.grey,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Text('${_soundLevel.toStringAsFixed(0)}%'),
          ),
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
          if (_lastSpeechTime != null)
            Text(
                'Last: ${DateTime.now().difference(_lastSpeechTime!).inSeconds}s ago'),
        ],
      ),
    );
  }

  void _listen() {
    if (!_isListening) {
      _fullText.clear();
      setState(() {
        _isListening = true;
        _successfulDetections = 0;
        _lastSpeechTime = null;
        _text = 'Listening... (Low volume mode active)';
      });
      _startListening();
    } else {
      setState(() {
        _isListening = false;
        _soundLevel = 0.0;
      });
      _speech.stop();
    }
  }

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }
}
