import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_image_to_text/flutter_image_to_text.dart';
import 'package:flutter_image_to_text/flutter_image_to_text_platform_interface.dart';
import 'package:flutter_image_to_text/flutter_image_to_text_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockFlutterImageToTextPlatform
    with MockPlatformInterfaceMixin
    implements FlutterImageToTextPlatform {

  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final FlutterImageToTextPlatform initialPlatform = FlutterImageToTextPlatform.instance;

  test('$MethodChannelFlutterImageToText is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelFlutterImageToText>());
  });

  test('getPlatformVersion', () async {
    FlutterImageToText flutterImageToTextPlugin = FlutterImageToText();
    MockFlutterImageToTextPlatform fakePlatform = MockFlutterImageToTextPlatform();
    FlutterImageToTextPlatform.instance = fakePlatform;

    expect(await flutterImageToTextPlugin.getPlatformVersion(), '42');
  });
}
