/// Troona's home screen widget bridge.
///
/// A plugin rather than a channel made by the activity: audio_service runs
/// the app's Dart without an activity when playback starts from the widget
/// or a headset with the app closed, and only plugins are registered on
/// that engine. The app talks to it through [channelName].
library;

/// The method channel the Android side answers on.
const channelName = 'troona/now_playing_widget';
