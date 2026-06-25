#ifndef FLUTTER_PLUGIN_FLUTTER_IMAGE_TO_TEXT_PLUGIN_H_
#define FLUTTER_PLUGIN_FLUTTER_IMAGE_TO_TEXT_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <memory>

namespace flutter_image_to_text {

class FlutterImageToTextPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows *registrar);

  FlutterImageToTextPlugin();

  virtual ~FlutterImageToTextPlugin();

  // Disallow copy and assign.
  FlutterImageToTextPlugin(const FlutterImageToTextPlugin&) = delete;
  FlutterImageToTextPlugin& operator=(const FlutterImageToTextPlugin&) = delete;

  // Called when a method is called on this plugin's channel from Dart.
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue> &method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
};

}  // namespace flutter_image_to_text

#endif  // FLUTTER_PLUGIN_FLUTTER_IMAGE_TO_TEXT_PLUGIN_H_
