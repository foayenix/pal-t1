/// Set in pubspec.yaml too. A test keeps the two the same.
const palVersion = '1.0.0';

/// Where people can write to, from `--dart-define=PAL_CONTACT=...`. Empty in a
/// build without it.
const palContact = String.fromEnvironment('PAL_CONTACT');

/// Who publishes this build, from `--dart-define=PAL_PUBLISHER=...`.
const palPublisher = String.fromEnvironment('PAL_PUBLISHER');

/// The recognition server, from `--dart-define=PAL_API_URL=https://...`. A
/// build without it has no scanning and no AI check-in, but does all the rest.
const palApiUrl = String.fromEnvironment('PAL_API_URL');
