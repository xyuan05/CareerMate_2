import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../core/errors/app_exception.dart';
import 'careermate_service.dart';

/// SpeechToTextService (Class Diagram, Section 4.3). Records the spoken answer on the
/// device and sends the audio to the backend, which forwards it to the external
/// Speech-to-Text Service (FR19, FR20). The temporary recording is deleted
/// immediately after it is sent, so audio is not stored (Section 4.10.2).
class SpeechToTextService {
  SpeechToTextService(this._backend);

  final CareerMateService _backend;
  final AudioRecorder _recorder = AudioRecorder();
  String? _currentPath;

  static const _mimeType = 'audio/mp4';

  /// Requests microphone permission if needed. Returns false when it is denied.
  Future<bool> ensurePermission() => _recorder.hasPermission();

  Future<void> startRecording() async {
    if (!await ensurePermission()) {
      throw const AppException(
        'Microphone permission is required to record your answer. '
        'Please allow microphone access in your device settings.',
        reason: 'microphone-denied',
      );
    }
    final dir = await getTemporaryDirectory();
    _currentPath =
        '${dir.path}${Platform.pathSeparator}answer_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 64000,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: _currentPath!,
    );
  }

  /// Stops recording and returns the transcript produced by the Speech-to-Text Service.
  Future<String> stopAndTranscribe() async {
    final path = await _recorder.stop() ?? _currentPath;
    _currentPath = null;
    if (path == null) {
      throw const AppException('No recording was captured. Please try again.');
    }
    final file = File(path);
    try {
      final bytes = await file.readAsBytes();
      return await _backend.transcribeAnswer(audio: bytes, mimeType: _mimeType);
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  /// Discards an in-progress recording without transcribing it.
  Future<void> cancel() async {
    if (await _recorder.isRecording()) await _recorder.cancel();
    final path = _currentPath;
    _currentPath = null;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> dispose() => _recorder.dispose();
}
