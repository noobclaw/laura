import 'package:flutter/material.dart';

import 'dictation_controller.dart';
import 'note.dart';
import 'tool_module.dart';
import 'ui/home_screen.dart';
import 'whisper_recorder.dart';

/// EchoJot: offline voice notes. The store and the dictation controller are
/// created once and shared with every screen; everything the shell needs sits
/// behind [ToolModule].
class EchoJotTool extends ToolModule {
  NoteStore? _store;

  /// One controller (and therefore one native recognizer client) for the whole
  /// app: probing from a second place could knock a live session over, because
  /// the system recognition service is effectively single-client.
  final DictationController dictation = DictationController(recorder: debugRecorder);

  /// Integration-test seam: the simulator has no microphone, so the
  /// acceptance test hands in a recorder that writes a prepared speech WAV.
  /// Everything after the recorder (Whisper, the note store) is the real path.
  @visibleForTesting
  static WhisperRecorder? debugRecorder;

  /// Opened by main() before the first frame. Never throws: if the app directory
  /// is unavailable we fall back to a volatile store that reports the problem,
  /// so the app runs instead of showing a blank screen.
  Future<NoteStore> open() async {
    if (_store != null) return _store!;
    try {
      return _store = await NoteStore.open();
    } catch (e) {
      debugPrint('note store unavailable: $e');
      return _store = NoteStore.volatileFallback(e);
    }
  }

  NoteStore? get storeOrNull => _store;

  @override
  Widget buildHome(BuildContext context) {
    final store = _store;
    if (store == null) return const Center(child: CircularProgressIndicator());
    return EchoJotHome(store: store, controller: dictation);
  }
}
