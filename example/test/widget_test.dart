import 'package:flutter_image_to_text_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Verify Detector screen loaded', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that AppBar title is present.
    expect(find.text('AI Vision Detector & Mapper'), findsOneWidget);
  });
}
