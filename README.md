# flutter_image_to_text

A Flutter plugin for real-time and static object detection using TensorFlow Lite (`tflite_flutter`) and the camera stream.

## Features

- **Live Object Detection**: Perform real-time object detection directly from the camera feed.
- **Image Conversion Utility**: Easily convert `CameraImage` frames (YUV420 on Android, BGRA8888 on iOS) into standard RGB format compatible with ML models.
- **Background Isolates Support**: Run CPU-heavy inference operations in background isolates to avoid blocking the main UI thread.

## Installation

Add `flutter_image_to_text` to your `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_image_to_text:
    path: ../flutter_image_to_text # Or pub version once published
```

## Getting Started

### 1. Add TFLite Model and Labels

Place your `.tflite` model (e.g. `ssd_mobilenet.tflite`) and category labels file (e.g. `labels.txt`) under your project's assets directory:

```yaml
flutter:
  assets:
    - assets/ssd_mobilenet.tflite
    - assets/labels.txt
```

### 2. Usage Example

Initialize the `TFLiteObjectDetector` and run object detection:

```dart
import 'package:camera/camera.dart';
import 'package:flutter_image_to_text/flutter_image_to_text.dart';

// 1. Initialize detector
final detector = await TFLiteObjectDetector.initialize(
  modelPath: 'assets/ssd_mobilenet.tflite',
  labelsPath: 'assets/labels.txt',
  inputSize: 300, // input shape of your model
);

// 2. Perform object detection from CameraImage stream
cameraController.startImageStream((CameraImage cameraImage) {
  // Convert frame format
  final image = ImageUtils.convertCameraImage(cameraImage);
  if (image != null) {
    // Run detection
    final List<Detection> detections = detector.detect(image, threshold: 0.5);
    for (var detection in detections) {
      print('Detected: ${detection.label} (${detection.confidence * 100}%) at ${detection.boundingBox}');
    }
  }
});
```

Don't forget to call `detector.dispose()` when the screen is destroyed.
