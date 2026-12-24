/// What is known of a song's loudness: [lufs] null when it has none to go
/// by (a file that cannot be read, or silence).
final class LoudnessReading {
  const LoudnessReading(this.lufs);

  final double? lufs;
}
