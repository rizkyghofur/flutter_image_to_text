import 'dart:ui';

/// Represents a single detected object with its label, confidence, and bounding box.
class Detection {
  /// The bounding box coordinates of the detected object relative to the image size.
  final Rect boundingBox;

  /// The category label/name of the detected object.
  final String label;

  /// The confidence score of the detection, ranging from 0.0 to 1.0.
  final double confidence;

  Detection({
    required this.boundingBox,
    required this.label,
    required this.confidence,
  });

  @override
  String toString() {
    return 'Detection(label: $label, confidence: ${(confidence * 100).toStringAsFixed(1)}%, box: $boundingBox)';
  }
}
