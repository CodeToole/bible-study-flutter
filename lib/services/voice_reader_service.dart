import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/verse.dart';

enum VoicePlaybackState { stopped, playing, paused }

/// Cross-platform Scripture Voice Reader powered by flutter_tts
/// (Web Speech API on web, Windows SAPI on Windows ARM64/x64, native TTS on Android/iOS/macOS).
class VoiceReaderService {
  VoiceReaderService._();
  static final VoiceReaderService instance = VoiceReaderService._();

  FlutterTts? _tts;
  bool _initialized = false;
  bool _available = true;
  int _sessionToken = 0;

  List<Verse> _queue = [];
  int _currentIndex = -1;

  final ValueNotifier<VoicePlaybackState> playbackState =
      ValueNotifier<VoicePlaybackState>(VoicePlaybackState.stopped);
  final ValueNotifier<Verse?> activeVerse = ValueNotifier<Verse?>(null);
  final ValueNotifier<double> speechRate = ValueNotifier<double>(1.0);
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  static const List<double> speedOptions = [0.75, 1.0, 1.25, 1.5, 1.75];

  bool get isAvailable => _available;
  bool get isPlaying => playbackState.value == VoicePlaybackState.playing;
  bool get isPaused => playbackState.value == VoicePlaybackState.paused;
  bool get isActive => playbackState.value != VoicePlaybackState.stopped;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final tts = FlutterTts();
      _tts = tts;

      await tts.setLanguage('en-US');
      await tts.setSpeechRate(_platformRate(speechRate.value));
      await tts.setVolume(1.0);
      await tts.setPitch(1.0);

      tts.setCompletionHandler(() {
        _onUtteranceComplete(_sessionToken);
      });
      tts.setErrorHandler((msg) {
        debugPrint('VoiceReader TTS error: $msg');
        lastError.value = msg?.toString();
        playbackState.value = VoicePlaybackState.stopped;
        activeVerse.value = null;
      });
    } catch (e) {
      debugPrint('VoiceReader unavailable on this platform/environment: $e');
      _available = false;
      lastError.value = 'Voice reader is not available on this device.';
    }
  }

  /// Maps user-facing multiplier (0.75x - 1.75x) to flutter_tts platform rate.
  double _platformRate(double multiplier) {
    if (kIsWeb) {
      return multiplier.clamp(0.5, 2.0);
    }
    // On native mobile/Windows, 0.5 is normal speech rate in flutter_tts.
    return (multiplier * 0.5).clamp(0.25, 1.0);
  }

  Future<void> setSpeed(double multiplier) async {
    speechRate.value = multiplier;
    if (_tts != null && _available) {
      try {
        await _tts!.setSpeechRate(_platformRate(multiplier));
      } catch (_) {}
    }
    // If currently playing, restart the current verse at the new speed.
    if (playbackState.value == VoicePlaybackState.playing &&
        _currentIndex >= 0 &&
        _currentIndex < _queue.length) {
      final token = ++_sessionToken;
      await _speakCurrent(token);
    }
  }

  /// Starts reading a list of verses sequentially.
  Future<void> speakVerses(List<Verse> verses) async {
    if (verses.isEmpty) return;
    await _ensureInitialized();
    if (!_available || _tts == null) return;

    lastError.value = null;
    final token = ++_sessionToken;
    try {
      await _tts!.stop();
    } catch (_) {}

    _queue = List<Verse>.from(verses);
    _currentIndex = 0;
    playbackState.value = VoicePlaybackState.playing;
    await _speakCurrent(token);
  }

  Future<void> _speakCurrent(int token) async {
    if (token != _sessionToken) return;
    if (_currentIndex < 0 || _currentIndex >= _queue.length) {
      await stop();
      return;
    }

    final verse = _queue[_currentIndex];
    activeVerse.value = verse;
    final text = verse.plainText;
    if (text.isEmpty) {
      _currentIndex++;
      await _speakCurrent(token);
      return;
    }

    try {
      await _tts!.setSpeechRate(_platformRate(speechRate.value));
      await _tts!.speak(text);
    } catch (e) {
      debugPrint('VoiceReader speak error: $e');
      lastError.value = 'Could not play audio on this device.';
      await stop();
    }
  }

  void _onUtteranceComplete(int token) {
    if (token != _sessionToken) return;
    if (playbackState.value != VoicePlaybackState.playing) return;
    _currentIndex++;
    if (_currentIndex < _queue.length) {
      _speakCurrent(token);
    } else {
      playbackState.value = VoicePlaybackState.stopped;
      activeVerse.value = null;
      _queue = [];
      _currentIndex = -1;
    }
  }

  Future<void> pause() async {
    if (playbackState.value != VoicePlaybackState.playing) return;
    _sessionToken++;
    playbackState.value = VoicePlaybackState.paused;
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  Future<void> resume() async {
    if (playbackState.value != VoicePlaybackState.paused) return;
    if (_currentIndex < 0 || _currentIndex >= _queue.length) {
      await stop();
      return;
    }
    final token = ++_sessionToken;
    playbackState.value = VoicePlaybackState.playing;
    await _speakCurrent(token);
  }

  Future<void> togglePlayPause() async {
    if (isPlaying) {
      await pause();
    } else if (isPaused) {
      await resume();
    }
  }

  Future<void> stop() async {
    _sessionToken++;
    playbackState.value = VoicePlaybackState.stopped;
    activeVerse.value = null;
    _queue = [];
    _currentIndex = -1;
    try {
      await _tts?.stop();
    } catch (_) {}
  }
}
