// Voice Notes Feature
//
// NOTE: The standalone recorder/player UI stack (screens, cubits, widgets,
// services and the duplicate repository that wrote a second time to the
// voice_notes collection) was removed as dead code — it had no callers and the
// live Messaging composer (messaging/providers/audio_recorder_provider.dart)
// is the single voice-note implementation. Only the schema model is retained
// because it documents the voice_notes Firestore shape and is covered by tests.
library voice_notes;

// Models
export 'models/models.dart';
