/// The Mapbox public token used by the basemap and the reference-route lookup.
///
/// Public tokens are designed for client embedding, but they are still kept
/// out of the repository. Build with:
///   flutter run --dart-define=ACCESS_TOKEN=pk.your-public-token
///   flutter build apk --release --dart-define=ACCESS_TOKEN=pk...
library;

const String mapboxAccessToken = String.fromEnvironment(
  'ACCESS_TOKEN',
  defaultValue: 'YOUR_MAPBOX_PUBLIC_TOKEN',
);
