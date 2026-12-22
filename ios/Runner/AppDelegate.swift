import Flutter
import UIKit
import Vision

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
    let registrar: FlutterPluginRegistrar? = engineBridge.pluginRegistry.registrar(forPlugin: "KickasVinReader")
    if let registrar {
      VinReader.register(messenger: registrar.messenger())
    }
  }
}

/// Lecture d'une photo de VIN (plaque, pare-brise, carte grise) avec Vision, sur le téléphone :
/// lignes de texte et codes-barres. Le VIN est cherché côté Dart.
enum VinReader {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "kickas/vin_reader", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "read",
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let answer = read(path: path)
        DispatchQueue.main.async { result(answer) }
      }
    }
  }

  private static func read(path: String) -> Any {
    guard let image = UIImage(contentsOfFile: path), let cgImage = image.cgImage else {
      return FlutterError(code: "image", message: "Photo illisible", details: nil)
    }
    let text = VNRecognizeTextRequest()
    text.recognitionLevel = .accurate
    // Un VIN n'est pas un mot : pas de correction orthographique.
    text.usesLanguageCorrection = false
    text.recognitionLanguages = ["fr-FR", "en-US"]
    #if targetEnvironment(simulator)
      // Le simulateur n'a pas l'accélération matérielle de Vision (« Could not create inference context »).
      text.usesCPUOnly = true
    #endif
    let codes = VNDetectBarcodesRequest()
    let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation(image), options: [:])
    // Chaque lecture à part : un code-barres lu reste utile même si le texte échoue, et inversement.
    let textOk = (try? handler.perform([text])) != nil
    let codesOk = (try? handler.perform([codes])) != nil
    if !textOk && !codesOk {
      return FlutterError(code: "vision", message: "Photo illisible", details: nil)
    }
    let lines = (text.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    let barcodes = (codes.results ?? []).compactMap { $0.payloadStringValue }
    return ["lines": lines, "barcodes": barcodes]
  }

  private static func orientation(_ image: UIImage) -> CGImagePropertyOrientation {
    switch image.imageOrientation {
    case .up: return .up
    case .down: return .down
    case .left: return .left
    case .right: return .right
    case .upMirrored: return .upMirrored
    case .downMirrored: return .downMirrored
    case .leftMirrored: return .leftMirrored
    case .rightMirrored: return .rightMirrored
    @unknown default: return .up
    }
  }
}
