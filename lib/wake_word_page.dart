import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'services/wake_word_service.dart';

class WakeWordPage extends StatefulWidget {
  const WakeWordPage({super.key});

  @override
  State<WakeWordPage> createState() => _WakeWordPageState();
}

class _WakeWordPageState extends State<WakeWordPage> {
  final WakeWordService _svc = WakeWordService.instance;
  final stt.SpeechToText _stt = stt.SpeechToText();

  bool _isWakeListening = false;
  bool _isCapturingCmd = false;
  String _status = 'Idle';
  String _lastCommand = '';

  @override
  void initState() {
    super.initState();
    _svc.onWakeWordHeard = _onWake;
    _svc.onCaptureCommand = _captureOnceViaSTT;
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // Request mic permission up-front
    await Permission.microphone.request();
    await _svc.init();
  }

  Future<String?> _captureOnceViaSTT() async {
    setState(() {
      _isCapturingCmd = true;
      _status = 'Wake word heard. Listening for command...';
    });

    try {
      final available = await _stt.initialize();
      if (!available) {
        setState(() {
          _isCapturingCmd = false;
          _status = 'Speech not available on device';
        });
        return null;
      }

      final completer = Completer<String?>();
      String buffer = '';

      _stt.listen(
        listenFor: const Duration(seconds: 8),
        pauseFor: const Duration(seconds: 2),
        partialResults: true,
        onResult: (result) {
          buffer = result.recognizedWords.trim();
          if (result.finalResult) {
            completer.complete(buffer);
          }
        },
      );

      final text = await completer.future.timeout(const Duration(seconds: 12),
          onTimeout: () => buffer.isNotEmpty ? buffer : null);
      await _stt.stop();

      setState(() {
        _isCapturingCmd = false;
        _lastCommand = text ?? '';
        _status = text == null || text.isEmpty
            ? 'No command captured'
            : 'Command captured: "$text" (sent)';
      });
      return text;
    } catch (_) {
      await _stt.stop();
      setState(() {
        _isCapturingCmd = false;
        _status = 'Failed to capture command';
      });
      return null;
    }
  }

  void _onWake() {
    setState(() {
      _status = 'Wake word detected!';
    });
  }

  Future<void> _toggleWake() async {
    if (_isWakeListening) {
      await _svc.stop();
      setState(() {
        _isWakeListening = false;
        _status = 'Wake word stopped';
      });
    } else {
      await _svc.start();
      setState(() {
        _isWakeListening = true;
        _status = 'Listening for wake word...';
      });
    }
  }

  @override
  void dispose() {
    _svc.onWakeWordHeard = null;
    _svc.onCaptureCommand = null;
    _stt.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wake Word + Command')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_status, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            if (_lastCommand.isNotEmpty) Text('Last command: $_lastCommand'),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isCapturingCmd ? null : _toggleWake,
                    child: Text(_isWakeListening
                        ? 'Stop Wake Word'
                        : 'Start Wake Word'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
