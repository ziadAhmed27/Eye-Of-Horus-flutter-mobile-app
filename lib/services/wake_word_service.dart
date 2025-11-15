import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_wake_word/flutter_wake_word.dart';
import 'package:flutter_wake_word/use_model.dart';
import 'package:flutter_wake_word/instance_config.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';

/// Simple background-capable wake word + command capture service.
///
/// Flow:
/// - Start wake word detection (package model) continuously.
/// - On wake word event -> enable command capture window (via provided callback).
/// - If you want speech-to-intent from the package, pipe the recognized phrase
///   directly to the API as the command.
class WakeWordService {
  WakeWordService._();
  static final WakeWordService instance = WakeWordService._();

  final UseModel _useModel = UseModel();

  // State
  bool _initialized = false;
  bool _listening = false;

  // Callbacks to your app/UI
  VoidCallback? onWakeWordHeard; // Called when wake word is detected
  Future<String?> Function()?
      onCaptureCommand; // Should capture a command string

  // If you still want to send to your AI endpoint from here
  String aiEndpoint =
      'https://server2-production-3173.up.railway.app/api/ai_req';

  // License: only needed if vendor provided you a key.
  String? licenseKey; // optional

  // Demo model name from the package docs; replace with your model name if needed.
  // Typically the model binary is handled internally by the plugin.
  static const String _demoModelName = 'demo_model';

  Future<void> init({String? licenseKeyOverride}) async {
    if (_initialized) return;

    // Microphone permission (Android/iOS) to allow continuous audio capture
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      if (kDebugMode) {
        print('[WakeWordService] Microphone permission not granted');
      }
      return;
    }

    // Set license if any
    final key = licenseKeyOverride ?? licenseKey;
    if (key != null && key.isNotEmpty) {
      await _useModel.setKeywordDetectionLicense(key);
    }

    // Load one instance with default/demo model
    final config = InstanceConfig(
      id: 'wake_demo',
      modelName:
          _demoModelName, // replace with your provided model name if needed
      threshold: 0.5, // adjust based on false positive/negative behavior
      bufferCnt: 5,
      sticky: true, // on Android may request foreground-like persistence
    );

    await _useModel.addInstance(config, _onWakeEvent);

    _initialized = true;
  }

  Future<void> start() async {
    if (!_initialized) {
      await init();
    }
    if (_listening) return;
    await _useModel.startListening();
    _listening = true;
  }

  Future<void> stop() async {
    if (!_listening) return;
    await _useModel.stopListening();
    _listening = false;
  }

  Future<void> dispose() async {
    await stop();
    // No explicit remove needed for single instance in this simple service
  }

  void _onWakeEvent(Map<String, dynamic> event) async {
    if (kDebugMode) {
      print('[WakeWordService] Wake event: $event');
    }

    // Notify UI that wake word was heard
    onWakeWordHeard?.call();

    // Capture command using provided strategy
    final String? command = await onCaptureCommand?.call();

    if (command != null && command.trim().isNotEmpty) {
      await _sendCommandToAi(command.trim());
    }
  }

  Future<void> _sendCommandToAi(String command) async {
    try {
      final resp = await http
          .post(
            Uri.parse(aiEndpoint),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"speech": command}),
          )
          .timeout(const Duration(seconds: 15));

      if (kDebugMode) {
        print('[WakeWordService] AI resp ${resp.statusCode}: ${resp.body}');
      }
    } catch (e) {
      if (kDebugMode) {
        print('[WakeWordService] AI error: $e');
      }
    }
  }
}
