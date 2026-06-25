import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_image_to_text/flutter_image_to_text.dart';
import 'package:image/image.dart' as imglib;
import 'package:image_picker/image_picker.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TFLite Object Detector & Mapper',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF6200EE),
          secondary: Color(0xFF03DAC6),
          surface: Color(0xFF1E1E1E),
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF1E1E1E),
          elevation: 4,
        ),
      ),
      home: const DetectorScreen(),
    );
  }
}

class DetectorScreen extends StatefulWidget {
  const DetectorScreen({super.key});

  @override
  State<DetectorScreen> createState() => _DetectorScreenState();
}

class _DetectorScreenState extends State<DetectorScreen> {
  TFLiteObjectDetector? _detector;
  bool _isModelLoading = false;
  bool _isProcessing = false;
  String _status = 'Initializing...';

  File? _imageFile;
  List<Detection> _detections = [];
  String _tensorInfo = '';
  double _threshold = 0.40;

  DetectorModelType _selectedModelType = DetectorModelType.ssdMobileNet;

  static const Map<DetectorModelType, String> _modelLabels = {
    DetectorModelType.ssdMobileNet: 'SSD MobileNet',
    DetectorModelType.efficientDet: 'EfficientDet Lite',
    DetectorModelType.yoloV8: 'YOLOv8',
    DetectorModelType.yoloV5: 'YOLOv5',
    DetectorModelType.model1: 'Model 1',
    DetectorModelType.model2: 'Model 2',
    DetectorModelType.mobileNetV2: 'MobileNet V2 (ImageNet)',
  };

  @override
  void initState() {
    super.initState();
    _initializeDetector(_selectedModelType);
  }

  Future<void> _initializeDetector(DetectorModelType modelType) async {
    setState(() {
      _isModelLoading = true;
      _status = 'Loading ${_modelLabels[modelType]}...';
      _detections = [];
    });

    _detector?.dispose();
    _detector = null;

    try {
      _detector = await TFLiteObjectDetector.initialize(modelType: modelType);
      
      String info = '';
      try {
        final inputTensors = _detector!.interpreter.getInputTensors();
        final outputTensors = _detector!.interpreter.getOutputTensors();
        info += 'Input Tensors:\n';
        for (var t in inputTensors) {
          info += ' - ${t.name}: ${t.shape} (${t.type.toString().split('.').last})\n';
        }
        info += 'Output Tensors:\n';
        for (var t in outputTensors) {
          info += ' - ${t.name}: ${t.shape} (${t.type.toString().split('.').last})\n';
        }
      } catch (e) {
        info = 'Error reading tensor info: $e';
      }

      setState(() {
        _tensorInfo = info;
        _status = '${_modelLabels[modelType]} loaded. Pick an image to begin!';
        _isModelLoading = false;
      });
    } catch (e) {
      setState(() {
        _tensorInfo = '';
        _status = 'Failed to load model: $e';
        _isModelLoading = false;
      });
    }
  }

  Future<void> _switchModel(DetectorModelType newModelType) async {
    if (newModelType == _selectedModelType || _isModelLoading) return;
    setState(() {
      _selectedModelType = newModelType;
    });
    await _initializeDetector(newModelType);
    if (_imageFile != null) {
      _processImage(_imageFile!);
    }
  }

  /// Maps the general coco/imagenet labels into custom specific categories shown in the screenshot.
  String _mapLabelToCategory(String rawLabel) {
    final clean = rawLabel.toLowerCase().trim();
    
    if (clean.contains('cell phone') ||
        clean.contains('phone') ||
        clean.contains('telephone') ||
        clean.contains('tablet') ||
        clean.contains('ipad')) {
      return 'Smartphone and Tablet';
    } else if (clean.contains('headphone') ||
        clean.contains('earphone') ||
        clean.contains('headset') ||
        clean.contains('speaker') ||
        clean.contains('audio') ||
        clean.contains('microphone')) {
      return 'Audio';
    } else if (clean.contains('watch') ||
        clean.contains('smartwatch') ||
        clean.contains('band') ||
        clean.contains('wearable')) {
      return 'Wearables Device';
    } else if (clean.contains('mouse') ||
        clean.contains('keyboard') ||
        clean.contains('laptop') ||
        clean.contains('notebook') ||
        clean.contains('computer') ||
        clean.contains('tv') ||
        clean.contains('monitor') ||
        clean.contains('screen') ||
        clean.contains('printer')) {
      return 'Computer Accessories';
    } else if (clean.contains('camera') ||
        clean.contains('video') ||
        clean.contains('webcam') ||
        clean.contains('lens')) {
      return 'Camera and Video';
    } else if (clean.contains('joystick') ||
        clean.contains('gamepad') ||
        clean.contains('controller') ||
        clean.contains('gaming') ||
        clean.contains('toy')) {
      return 'Gaming Support';
    } else if (clean.contains('storage') ||
        clean.contains('sd card') ||
        clean.contains('flashdisk') ||
        clean.contains('harddisk') ||
        clean.contains('drive')) {
      return 'Storage';
    }
    
    // Fallback for cables, chargers, cases, etc.
    return 'Mobile Accessories';
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'Smartphone and Tablet':
        return Colors.blueAccent;
      case 'Audio':
        return Colors.orangeAccent;
      case 'Wearables Device':
        return Colors.deepPurpleAccent;
      case 'Computer Accessories':
        return Colors.tealAccent;
      case 'Camera and Video':
        return Colors.redAccent;
      case 'Gaming Support':
        return Colors.pinkAccent;
      case 'Storage':
        return Colors.amberAccent;
      case 'Mobile Accessories':
      default:
        return Colors.grey;
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isModelLoading || _isProcessing) return;

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile == null) return;

    final file = File(pickedFile.path);
    setState(() {
      _imageFile = file;
      _detections = [];
    });

    await _processImage(file);
  }

  Future<void> _processImage(File file) async {
    if (_detector == null) return;

    setState(() {
      _isProcessing = true;
      _status = 'Processing image...';
    });

    try {
      final bytes = await file.readAsBytes();
      final decodedImage = imglib.decodeImage(bytes);

      if (decodedImage != null) {
        // Run detection
        final detections = _detector!.detect(decodedImage, threshold: _threshold);
        setState(() {
          _detections = detections;
          _status = 'Detection complete. Found ${detections.length} objects.';
        });
      } else {
        setState(() {
          _status = 'Error: Could not decode image.';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error processing image: $e';
      });
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  @override
  void dispose() {
    _detector?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Vision Detector & Mapper'),
        backgroundColor: const Color(0xFF1E1E1E),
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButton<DetectorModelType>(
              value: _selectedModelType,
              dropdownColor: const Color(0xFF1E1E1E),
              underline: const SizedBox(),
              icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
              onChanged: _isModelLoading
                  ? null
                  : (DetectorModelType? value) {
                      if (value != null) _switchModel(value);
                    },
              items: DetectorModelType.values
                  .map(
                    (type) => DropdownMenuItem(
                      value: type,
                      child: Text(
                        _modelLabels[type]!,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Header Status Info
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            color: const Color(0xFF1E1E1E),
            child: Column(
              children: [
                Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _status.contains('Error') || _status.contains('Failed')
                        ? Colors.redAccent
                        : Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (_tensorInfo.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _tensorInfo,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: Colors.cyanAccent,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Main Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Image Display Card
                  Card(
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Container(
                      height: 350,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        border: Border.all(color: Colors.white10),
                      ),
                      child: _imageFile == null
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.photo_library_outlined,
                                    size: 64,
                                    color: Colors.white.withAlpha(76),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Pilih atau ambil foto untuk mulai',
                                    style: TextStyle(
                                      color: Colors.white.withAlpha(127),
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.file(
                                  _imageFile!,
                                  fit: BoxFit.contain,
                                ),
                                // Detection Painter
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    return CustomPaint(
                                      painter: BoundingBoxPainter(
                                        detections: _detections,
                                        mapLabelToCategory: _mapLabelToCategory,
                                        getCategoryColor: _getCategoryColor,
                                      ),
                                    );
                                  },
                                ),
                                if (_isProcessing)
                                  Container(
                                    color: Colors.black45,
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Button Actions
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _pickImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo),
                          label: const Text('Gallery'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6200EE),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _pickImage(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Kamera'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF03DAC6),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Threshold Slider
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Sensitivitas Deteksi (Threshold)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              Text(
                                '${(_threshold * 100).toStringAsFixed(0)}%',
                                style: const TextStyle(
                                  color: Color(0xFF03DAC6),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: _threshold,
                            min: 0.1,
                            max: 0.9,
                            activeColor: const Color(0xFF03DAC6),
                            inactiveColor: Colors.white24,
                            onChanged: (val) {
                              setState(() {
                                _threshold = val;
                              });
                            },
                            onChangeEnd: (val) {
                              if (_imageFile != null) {
                                _processImage(_imageFile!);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Detection Results List
                  if (_detections.isNotEmpty) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Hasil Deteksi & Mapping Kategori:',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _detections.length,
                      itemBuilder: (context, index) {
                        final det = _detections[index];
                        final category = _mapLabelToCategory(det.label);
                        final catColor = _getCategoryColor(category);

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: catColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        det.label,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Kategori: $category',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${(det.confidence * 100).toStringAsFixed(1)}%',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: catColor,
                                      ),
                                    ),
                                    const Text(
                                      'Confidence',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.white54,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BoundingBoxPainter extends CustomPainter {
  final List<Detection> detections;
  final String Function(String) mapLabelToCategory;
  final Color Function(String) getCategoryColor;

  BoundingBoxPainter({
    required this.detections,
    required this.mapLabelToCategory,
    required this.getCategoryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
    );

    for (var detection in detections) {
      final category = mapLabelToCategory(detection.label);
      final catColor = getCategoryColor(category);

      final paint = Paint()
        ..color = catColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0;

      final rect = Rect.fromLTRB(
        detection.boundingBox.left * size.width,
        detection.boundingBox.top * size.height,
        detection.boundingBox.right * size.width,
        detection.boundingBox.bottom * size.height,
      );

      // Draw Box
      canvas.drawRect(rect, paint);

      // Draw Text label
      textPainter.text = TextSpan(
        text: '${detection.label} (${(detection.confidence * 100).toStringAsFixed(0)}%)',
        style: TextStyle(
          color: Colors.black,
          backgroundColor: catColor,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(rect.left, rect.top - 18));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
