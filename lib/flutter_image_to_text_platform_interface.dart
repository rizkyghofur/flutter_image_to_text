import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'flutter_image_to_text_method_channel.dart';

abstract class FlutterImageToTextPlatform extends PlatformInterface {
  /// Constructs a FlutterImageToTextPlatform.
  FlutterImageToTextPlatform() : super(token: _token);

  static final Object _token = Object();

  static FlutterImageToTextPlatform _instance = MethodChannelFlutterImageToText();

  /// The default instance of [FlutterImageToTextPlatform] to use.
  ///
  /// Defaults to [MethodChannelFlutterImageToText].
  static FlutterImageToTextPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [FlutterImageToTextPlatform] when
  /// they register themselves.
  static set instance(FlutterImageToTextPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
