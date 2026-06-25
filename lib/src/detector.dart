import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as imglib;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'detection.dart';
import 'detector_model_type.dart';

/// Class to handle model loading, image preprocessing, and inference for object detection.
class TFLiteObjectDetector {
  final Interpreter interpreter;
  final List<String> labels;
  final int inputSize;
  final DetectorModelType modelType;

  TFLiteObjectDetector({
    required this.interpreter,
    required this.labels,
    this.inputSize = 300,
    this.modelType = DetectorModelType.ssdMobileNet,
  });

  /// Initializes the detector by loading the model and labels.
  ///
  /// [modelType] controls which bundled model is used. Asset paths and input
  /// sizes are resolved automatically unless you pass explicit overrides.
  static Future<TFLiteObjectDetector> initialize({
    String? modelPath,
    String labelsPath = 'packages/flutter_image_to_text/assets/labels.txt',
    int? inputSize,
    int numThreads = 2,
    DetectorModelType modelType = DetectorModelType.ssdMobileNet,
  }) async {
    // Resolve default model path based on modelType
    final resolvedModelPath = modelPath ?? _defaultModelPath(modelType);

    final options = InterpreterOptions()..threads = numThreads;
    final interpreter =
        await Interpreter.fromAsset(resolvedModelPath, options: options);

    // Resolve default inputSize based on modelType or input tensor
    final inputTensors = interpreter.getInputTensors();
    int resolvedInputSize = inputSize ?? _defaultInputSize(modelType);
    if (inputSize == null && inputTensors.isNotEmpty) {
      final shape = inputTensors.first.shape;
      if (shape.length >= 3) {
        resolvedInputSize = shape[1];
      }
    }

    final outputTensors = interpreter.getOutputTensors();
    final isClassification1001 = outputTensors.isNotEmpty &&
        outputTensors.first.shape.length == 2 &&
        outputTensors.first.shape[1] == 1001;

    // Load labels from assets
    final resolvedLabelsPath = labelsPath ==
                'packages/flutter_image_to_text/assets/labels.txt' &&
            (modelType == DetectorModelType.mobileNetV2 || isClassification1001)
        ? 'packages/flutter_image_to_text/assets/imagenet_labels.txt'
        : labelsPath;

    final labelsRaw = await rootBundle.loadString(resolvedLabelsPath);
    final labels = labelsRaw
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    return TFLiteObjectDetector(
      interpreter: interpreter,
      labels: labels,
      inputSize: resolvedInputSize,
      modelType: modelType,
    );
  }

  /// Returns the default bundled asset path for a given [modelType].
  static String _defaultModelPath(DetectorModelType modelType) {
    switch (modelType) {
      case DetectorModelType.efficientDet:
        return 'packages/flutter_image_to_text/assets/efficientdet_lite.tflite';
      case DetectorModelType.yoloV8:
        return 'packages/flutter_image_to_text/assets/yolov8.tflite';
      case DetectorModelType.yoloV5:
        return 'packages/flutter_image_to_text/assets/yolov5.tflite';
      case DetectorModelType.ssdMobileNet:
        return 'packages/flutter_image_to_text/assets/ssd_mobilenet.tflite';
      case DetectorModelType.model1:
        return 'packages/flutter_image_to_text/assets/1.tflite';
      case DetectorModelType.model2:
        return 'packages/flutter_image_to_text/assets/2.tflite';
      case DetectorModelType.mobileNetV2:
        return 'packages/flutter_image_to_text/assets/mobilenet_v2.tflite';
    }
  }

  /// Returns the default input size (width/height in pixels) for a given [modelType].
  static int _defaultInputSize(DetectorModelType modelType) {
    switch (modelType) {
      case DetectorModelType.efficientDet:
        return 320;
      case DetectorModelType.yoloV8:
        return 640;
      case DetectorModelType.yoloV5:
        return 640;
      case DetectorModelType.ssdMobileNet:
        return 300;
      case DetectorModelType.model1:
        return 320;
      case DetectorModelType.model2:
        return 640;
      case DetectorModelType.mobileNetV2:
        return 224;
    }
  }

  /// Runs object detection inference on a pre-loaded [imglib.Image].
  List<Detection> detect(imglib.Image image, {double threshold = 0.5}) {
    // 1. Preprocess: Resize and format input
    final resized =
        imglib.copyResize(image, width: inputSize, height: inputSize);

    // Prepare input tensor: shape [1, inputSize, inputSize, 3]
    final inputTensors = interpreter.getInputTensors();
    final outputTensors = interpreter.getOutputTensors();
    debugPrint('TFLite Model Info: modelType=$modelType');
    for (int i = 0; i < inputTensors.length; i++) {
      debugPrint(
          '  Input Tensor $i: name=${inputTensors[i].name}, shape=${inputTensors[i].shape}, type=${inputTensors[i].type}');
    }
    for (int i = 0; i < outputTensors.length; i++) {
      debugPrint(
          '  Output Tensor $i: name=${outputTensors[i].name}, shape=${outputTensors[i].shape}, type=${outputTensors[i].type}');
    }

    final isQuantized =
        inputTensors.isNotEmpty && inputTensors.first.type == TensorType.uint8;

    final input = List.generate(
      1,
      (_) => List.generate(
        inputSize,
        (y) => List.generate(
          inputSize,
          (x) {
            final pixel = resized.getPixel(x, y);
            if (isQuantized) {
              return [
                pixel.r.toInt(),
                pixel.g.toInt(),
                pixel.b.toInt(),
              ];
            } else {
              // MobileNet V3 (model1) expects [0, 1] normalization, while V2/SSD expects [-1, 1]
              if (modelType == DetectorModelType.model1) {
                return [
                  pixel.r / 255.0,
                  pixel.g / 255.0,
                  pixel.b / 255.0,
                ];
              } else {
                return [
                  (pixel.r - 127.5) / 127.5,
                  (pixel.g - 127.5) / 127.5,
                  (pixel.b - 127.5) / 127.5,
                ];
              }
            }
          },
        ),
      ),
    );

    // 2. Perform Inference & Output Parsing based on Model Type
    final isClassification =
        outputTensors.isNotEmpty && outputTensors.first.shape.length == 2;

    if (modelType == DetectorModelType.mobileNetV2 || isClassification) {
      return _runClassificationInference(input, threshold);
    } else if (modelType == DetectorModelType.yoloV8) {
      return _runYoloV8Inference(input, threshold);
    } else if (modelType == DetectorModelType.yoloV5) {
      return _runYoloV5Inference(input, threshold);
    } else {
      return _runStandardInference(input, threshold);
    }
  }

  /// Runs image classification inference using MobileNet V2.
  List<Detection> _runClassificationInference(
      List<dynamic> input, double threshold) {
    final outputTensors = interpreter.getOutputTensors();
    if (outputTensors.isEmpty) return [];

    final outputShape = outputTensors.first.shape;
    final numClasses = outputShape[1];

    final output = List.generate(1, (_) => List.filled(numClasses, 0.0));
    interpreter.run(input, output);

    final rawScores = output[0];

    // Check if outputs are raw logits (if any value is outside [0.0, 1.0], or they don't sum to ~1.0)
    bool needsSoftmax = false;
    double sum = 0.0;
    for (final score in rawScores) {
      if (score < 0.0 || score > 1.0) {
        needsSoftmax = true;
        break;
      }
      sum += score;
    }
    if ((sum - 1.0).abs() > 0.1) {
      needsSoftmax = true;
    }

    final List<double> scores;
    if (needsSoftmax) {
      final maxLogit = rawScores.reduce((a, b) => a > b ? a : b);
      final exps = rawScores.map((l) => math.exp(l - maxLogit)).toList();
      final sumExps = exps.reduce((a, b) => a + b);
      scores = exps.map((e) => e / sumExps).toList();
    } else {
      scores = rawScores;
    }

    final List<Detection> detections = [];

    for (int i = 0; i < numClasses; i++) {
      final score = scores[i];
      if (score >= threshold) {
        // If 1001 outputs, index 0 is background and classes start at 1.
        final labelIndex = numClasses == 1001 ? i - 1 : i;
        if (labelIndex >= 0 && labelIndex < labels.length) {
          final label = labels[labelIndex];

          // Draw full-screen bounding box since classification doesn't give coordinates
          detections.add(
            Detection(
              boundingBox: const Rect.fromLTRB(0.05, 0.05, 0.95, 0.95),
              label: label,
              confidence: score,
            ),
          );
        }
      }
    }

    detections.sort((a, b) => b.confidence.compareTo(a.confidence));
    return detections;
  }

  /// Standard SSD MobileNet / EfficientDet parsing (using 4 output tensors).
  List<Detection> _runStandardInference(List<dynamic> input, double threshold) {
    final outputTensors = interpreter.getOutputTensors();
    if (outputTensors.length < 4) {
      return [];
    }

    // Determine dynamic detection limits (e.g. 10, 25, or 100 boxes) based on output shapes
    final numBoxes = outputTensors[0].shape[1];

    final locations = List.generate(
        1, (_) => List.generate(numBoxes, (_) => List.filled(4, 0.0)));
    final classes = List.generate(1, (_) => List.filled(numBoxes, 0.0));
    final scores = List.generate(1, (_) => List.filled(numBoxes, 0.0));
    final numDetections = List.filled(1, 0.0);

    final outputs = {
      0: locations,
      1: classes,
      2: scores,
      3: numDetections,
    };

    interpreter.runForMultipleInputs([input], outputs);

    final List<Detection> detections = [];
    final count = numDetections[0].toInt().clamp(0, numBoxes);

    for (var i = 0; i < count; i++) {
      final score = scores[0][i];
      if (score >= threshold) {
        final classIndex = classes[0][i].toInt();
        // SSD MobileNet and EfficientDet COCO models are typically 1-indexed (index 0 background).
        // Since labels.txt is 0-indexed, we subtract 1.
        final labelIndex = (modelType == DetectorModelType.efficientDet ||
                modelType == DetectorModelType.model1 ||
                modelType == DetectorModelType.model2)
            ? classIndex
            : classIndex - 1;
        debugPrint(
            'TFLite DEBUG: classIndex=$classIndex, labelIndex=$labelIndex, labels.length=${labels.length}');
        final label = (labelIndex >= 0 && labelIndex < labels.length)
            ? labels[labelIndex]
            : 'Unknown';

        // Skip labels that are not relevant (n/a or Unknown)
        if (label == 'n/a' || label == 'Unknown') continue;

        final box = locations[0][i];
        final ymin = box[0];
        final xmin = box[1];
        final ymax = box[2];
        final xmax = box[3];

        detections.add(
          Detection(
            boundingBox: Rect.fromLTRB(xmin, ymin, xmax, ymax),
            label: label,
            confidence: score,
          ),
        );
      }
    }

    return detections;
  }

  /// YOLOv8 custom parsing (using 1 raw output tensor of shape [1, 84, 8400] and NMS).
  List<Detection> _runYoloV8Inference(List<dynamic> input, double threshold) {
    final outputTensors = interpreter.getOutputTensors();
    if (outputTensors.isEmpty) {
      return [];
    }

    // YOLOv8 output tensor shape: [1, 84, 8400]
    final outputShape = outputTensors.first.shape;
    final numElements = outputShape[1]; // 84
    final numCandidates = outputShape[2]; // 8400

    final output = List.generate(
        1,
        (_) =>
            List.generate(numElements, (_) => List.filled(numCandidates, 0.0)));
    interpreter.run(input, output);

    final rawOutputs = output[0];
    final numClasses = numElements - 4; // 80 classes

    final List<Detection> candidates = [];

    for (var c = 0; c < numCandidates; c++) {
      double maxScore = 0.0;
      int classId = -1;

      for (var cls = 0; cls < numClasses; cls++) {
        final score = rawOutputs[4 + cls][c];
        if (score > maxScore) {
          maxScore = score;
          classId = cls;
        }
      }

      if (maxScore >= threshold) {
        final label = classId < labels.length ? labels[classId] : 'Unknown';

        // Skip labels that are not relevant (n/a or Unknown)
        if (label == 'n/a' || label == 'Unknown') continue;

        // Box coordinates [x_center, y_center, width, height] (usually scaled to model input size)
        final cx = rawOutputs[0][c] / inputSize;
        final cy = rawOutputs[1][c] / inputSize;
        final w = rawOutputs[2][c] / inputSize;
        final h = rawOutputs[3][c] / inputSize;

        final xmin = (cx - w / 2).clamp(0.0, 1.0);
        final ymin = (cy - h / 2).clamp(0.0, 1.0);
        final xmax = (cx + w / 2).clamp(0.0, 1.0);
        final ymax = (cy + h / 2).clamp(0.0, 1.0);

        candidates.add(
          Detection(
            boundingBox: Rect.fromLTRB(xmin, ymin, xmax, ymax),
            label: label,
            confidence: maxScore,
          ),
        );
      }
    }

    return _runNMS(candidates, 0.45);
  }

  /// YOLOv5 custom parsing (using 1 raw output tensor of shape [1, 25200, 85] and NMS).
  List<Detection> _runYoloV5Inference(List<dynamic> input, double threshold) {
    final outputTensors = interpreter.getOutputTensors();
    if (outputTensors.isEmpty) {
      return [];
    }

    final outputShape = outputTensors.first.shape;
    final numCandidates = outputShape[1];
    final numElements = outputShape[2];

    final output = List.generate(
        1,
        (_) =>
            List.generate(numCandidates, (_) => List.filled(numElements, 0.0)));
    interpreter.run(input, output);

    final rawOutputs = output[0];
    final numClasses = numElements - 5;

    final List<Detection> candidates = [];

    for (var c = 0; c < numCandidates; c++) {
      final objectness = rawOutputs[c][4];
      if (objectness < threshold) continue;

      double maxScore = 0.0;
      int classId = -1;

      for (var cls = 0; cls < numClasses; cls++) {
        final score = rawOutputs[c][5 + cls];
        if (score > maxScore) {
          maxScore = score;
          classId = cls;
        }
      }

      final confidence = objectness * maxScore;

      if (confidence >= threshold) {
        final label = classId < labels.length ? labels[classId] : 'Unknown';
        if (label == 'n/a' || label == 'Unknown') continue;

        final cx = rawOutputs[c][0] / inputSize;
        final cy = rawOutputs[c][1] / inputSize;
        final w = rawOutputs[c][2] / inputSize;
        final h = rawOutputs[c][3] / inputSize;

        final xmin = (cx - w / 2).clamp(0.0, 1.0);
        final ymin = (cy - h / 2).clamp(0.0, 1.0);
        final xmax = (cx + w / 2).clamp(0.0, 1.0);
        final ymax = (cy + h / 2).clamp(0.0, 1.0);

        candidates.add(
          Detection(
            boundingBox: Rect.fromLTRB(xmin, ymin, xmax, ymax),
            label: label,
            confidence: confidence,
          ),
        );
      }
    }

    return _runNMS(candidates, 0.45);
  }

  /// Calculates Intersection-over-Union (IoU) of two bounding boxes.
  double _calculateIoU(Rect r1, Rect r2) {
    final intersectionX1 = r1.left > r2.left ? r1.left : r2.left;
    final intersectionY1 = r1.top > r2.top ? r1.top : r2.top;
    final intersectionX2 = r1.right < r2.right ? r1.right : r2.right;
    final intersectionY2 = r1.bottom < r2.bottom ? r1.bottom : r2.bottom;

    final intersectionWidth = intersectionX2 - intersectionX1;
    final intersectionHeight = intersectionY2 - intersectionY1;

    if (intersectionWidth <= 0 || intersectionHeight <= 0) {
      return 0.0;
    }

    final intersectionArea = intersectionWidth * intersectionHeight;
    final r1Area = r1.width * r1.height;
    final r2Area = r2.width * r2.height;

    return intersectionArea / (r1Area + r2Area - intersectionArea);
  }

  /// Runs Non-Max Suppression on candidates.
  List<Detection> _runNMS(List<Detection> candidates, double iouThreshold) {
    candidates.sort((a, b) => b.confidence.compareTo(a.confidence));
    final List<Detection> active = [];

    for (var candidate in candidates) {
      bool keep = true;
      for (var approved in active) {
        if (_calculateIoU(candidate.boundingBox, approved.boundingBox) >
            iouThreshold) {
          keep = false;
          break;
        }
      }
      if (keep) {
        active.add(candidate);
      }
    }
    return active;
  }

  /// Closes the interpreter to release native resources.
  void dispose() {
    interpreter.close();
  }
}
