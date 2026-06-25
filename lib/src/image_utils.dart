import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as imglib;

/// Utility functions for camera image format conversions and processing.
class ImageUtils {
  /// Converts a [CameraImage] into an [imglib.Image] based on format group.
  static imglib.Image? convertCameraImage(CameraImage cameraImage) {
    try {
      if (cameraImage.format.group == ImageFormatGroup.yuv420) {
        return convertYUV420ToImage(cameraImage);
      } else if (cameraImage.format.group == ImageFormatGroup.bgra8888) {
        return convertBGRA8888ToImage(cameraImage);
      } else if (cameraImage.format.group == ImageFormatGroup.jpeg) {
        return convertJPEGToImage(cameraImage);
      }
    } catch (e, stackTrace) {
      debugPrint('CameraImage conversion error: $e\n$stackTrace');
    }
    return null;
  }

  /// Converts YUV420 CameraImage to Image.
  static imglib.Image convertYUV420ToImage(CameraImage image) {
    final int width = image.width;
    final int height = image.height;

    final int yRowStride = image.planes[0].bytesPerRow;
    final int uvRowStride = image.planes[1].bytesPerRow;
    final int uvPixelStride = image.planes[1].bytesPerPixel!;

    final imglib.Image img = imglib.Image(width: width, height: height);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final int yIndex = y * yRowStride + x;
        final int uvIndex = (y / 2).floor() * uvRowStride + (x / 2).floor() * uvPixelStride;

        if (yIndex >= image.planes[0].bytes.length || uvIndex >= image.planes[1].bytes.length) {
          continue;
        }

        final yp = image.planes[0].bytes[yIndex];
        final up = image.planes[1].bytes[uvIndex];
        final vp = image.planes[2].bytes[uvIndex];

        // YUV to RGB conversion formula
        int r = (yp + vp * 1436 / 1024 - 179).round().clamp(0, 255);
        int g = (yp - up * 46549 / 131072 + 44 - vp * 93604 / 131072 + 91).round().clamp(0, 255);
        int b = (yp + up * 1814 / 1024 - 227).round().clamp(0, 255);

        img.setPixelRgb(x, y, r, g, b);
      }
    }
    return img;
  }

  /// Converts BGRA8888 CameraImage to Image.
  static imglib.Image convertBGRA8888ToImage(CameraImage cameraImage) {
    return imglib.Image.fromBytes(
      width: cameraImage.width,
      height: cameraImage.height,
      bytes: cameraImage.planes[0].bytes.buffer,
      order: imglib.ChannelOrder.bgra,
    );
  }

  /// Converts JPEG CameraImage to Image.
  static imglib.Image? convertJPEGToImage(CameraImage cameraImage) {
    return imglib.decodeJpg(cameraImage.planes[0].bytes);
  }
}
