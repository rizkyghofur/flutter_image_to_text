import 'flutter_image_to_text_platform_interface.dart';

export 'src/detection.dart';
export 'src/detector.dart';
export 'src/image_utils.dart';
export 'src/detector_model_type.dart';

class FlutterImageToText {
  Future<String?> getPlatformVersion() {
    return FlutterImageToTextPlatform.instance.getPlatformVersion();
  }
}
