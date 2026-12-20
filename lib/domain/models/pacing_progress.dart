class PacingProgress {
  const PacingProgress({
    this.isRunning = false,
    this.isPaused = false,
    this.currentLine = 0,
    this.totalLines = 0,
    this.currentByte = 0,
    this.totalBytes = 0,
  });

  static const PacingProgress idle = PacingProgress();

  final bool isRunning;
  final bool isPaused;
  final int currentLine;
  final int totalLines;
  final int currentByte;
  final int totalBytes;

  double get fraction {
    if (totalLines > 1) {
      return (currentLine / totalLines).clamp(0.0, 1.0);
    }
    if (totalBytes > 0) {
      return (currentByte / totalBytes).clamp(0.0, 1.0);
    }
    return 0.0;
  }
}
