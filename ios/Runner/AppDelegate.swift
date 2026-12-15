import Flutter
import UIKit
import MLKitVision
import MLKitTextRecognitionCommon
import MLKitTextRecognitionKorean

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PrescriptionOcr")!
    let channel = FlutterMethodChannel(name: "pilllens/ocr_lab", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "extractMlKitText" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let args = call.arguments as? [String: Any], let path = args["imagePath"] as? String else {
        result(FlutterError(code: "OCR_IMAGE_ERROR", message: nil, details: nil))
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        guard let image = UIImage(contentsOfFile: path), let cgImage = image.cgImage else {
          DispatchQueue.main.async { result(FlutterError(code: "ML_KIT_IMAGE_ERROR", message: nil, details: nil)) }
          return
        }
        let visionImage = VisionImage(image: image)
        visionImage.orientation = image.imageOrientation
        let sideways: Bool
        switch image.imageOrientation {
        case .left, .leftMirrored, .right, .rightMirrored: sideways = true
        default: sideways = false
        }
        let width = sideways ? cgImage.height : cgImage.width
        let height = sideways ? cgImage.width : cgImage.height
        let recognizer = TextRecognizer.textRecognizer(options: KoreanTextRecognizerOptions())
        recognizer.process(visionImage) { [recognizer] recognized, error in
          // 인식 완료까지 recognizer를 유지한다. 원문·파일 경로는 오류에 포함하지 않는다.
          _ = recognizer
          guard error == nil, let recognized = recognized else {
            DispatchQueue.main.async { result(FlutterError(code: "ML_KIT_OCR_ERROR", message: nil, details: nil)) }
            return
          }
          let lines: [[String: Any]] = recognized.blocks.enumerated().flatMap { blockIndex, block in
            block.lines.map { line in
              ["block": blockIndex, "text": line.text, "bbox": [
                line.frame.minX, line.frame.minY, line.frame.maxX, line.frame.maxY
              ], "elements": line.elements.map { element in
                ["text": element.text, "bbox": [
                  element.frame.minX, element.frame.minY, element.frame.maxX, element.frame.maxY
                ]] as [String: Any]
              }] as [String: Any]
            }
          }
          let payload: [String: Any] = [
            "text": recognized.text, "imageWidth": width, "imageHeight": height, "lines": lines
          ]
          DispatchQueue.main.async { result(payload) }
        }
      }
    }
  }
}
