#include "include/flutter_image_to_text/flutter_image_to_text_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "flutter_image_to_text_plugin.h"

void FlutterImageToTextPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  flutter_image_to_text::FlutterImageToTextPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
