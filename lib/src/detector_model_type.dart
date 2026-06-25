/// Supported object detection model architectures in the plugin.
enum DetectorModelType {
  /// Standard MobileNet Single Shot Detector (SSD) model (default).
  ssdMobileNet,

  /// Google EfficientDet-Lite model.
  efficientDet,

  /// YOLOv8 (Ultralytics) model.
  yoloV8,

  /// YOLOv5 (Ultralytics) model.
  yoloV5,

  /// 1.tflite model.
  model1,

  /// 2.tflite model.
  model2,

  /// MobileNet V2 ImageNet Classification model.
  mobileNetV2,
}
