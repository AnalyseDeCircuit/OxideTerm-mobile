import Flutter
import ImageIO
import PhotosUI
import UIKit
import UniformTypeIdentifiers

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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "TerminalPhotoPicker") {
      TerminalPhotoPicker.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SystemUrlOpener") {
      SystemUrlOpener.register(with: registrar)
    }
  }
}

private final class TerminalPhotoPicker: NSObject, FlutterPlugin, PHPickerViewControllerDelegate {
  private let registrar: FlutterPluginRegistrar
  private var reply: FlutterResult?

  private init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.oxideterm.oxidetermMobile/terminal_background",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(TerminalPhotoPicker(registrar: registrar), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "pickPhoto" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard reply == nil, let presenter = registrar.viewController else {
      result(FlutterError(code: "photoPickerUnavailable", message: nil, details: nil))
      return
    }
    var configuration = PHPickerConfiguration()
    configuration.filter = .images
    configuration.selectionLimit = 1
    configuration.preferredAssetRepresentationMode = .current
    let picker = PHPickerViewController(configuration: configuration)
    picker.modalPresentationStyle = .fullScreen
    picker.delegate = self
    reply = result
    presenter.present(picker, animated: true)
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let item = results.first?.itemProvider else {
      finish(nil)
      return
    }
    guard let type = item.registeredTypeIdentifiers.first(where: {
      UTType($0)?.conforms(to: .image) == true
    }) else {
      finish(FlutterError(code: "invalidPhoto", message: nil, details: nil))
      return
    }
    item.loadFileRepresentation(forTypeIdentifier: type) { [weak self] url, _ in
      // The item provider owns this URL; it is valid only inside this callback.
      let image = url.flatMap { TerminalPhotoPicker.normalizedPhoto(at: $0) }
      DispatchQueue.main.async { [weak self] in
        if let image {
          self?.finish(FlutterStandardTypedData(bytes: image))
        } else {
          self?.finish(FlutterError(code: "invalidPhoto", message: nil, details: nil))
        }
      }
    }
  }

  private func finish(_ value: Any?) {
    let result = reply
    reply = nil
    result?(value)
  }

  private static func normalizedPhoto(at url: URL) -> Data? {
    let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
    let thumbnailOptions = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 2048,
    ] as CFDictionary
    guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions)
    else {
      return nil
    }
    let preservesAlpha: Bool
    switch image.alphaInfo {
    case .first, .last, .premultipliedFirst, .premultipliedLast, .alphaOnly:
      preservesAlpha = true
    default:
      preservesAlpha = false
    }
    let format = preservesAlpha ? UTType.png : UTType.jpeg
    let imageOptions = preservesAlpha
      ? nil : [kCGImageDestinationLossyCompressionQuality: 0.94] as CFDictionary
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(
      data, format.identifier as CFString, 1, nil
    ) else {
      return nil
    }
    CGImageDestinationAddImage(destination, image, imageOptions)
    return CGImageDestinationFinalize(destination) ? data as Data : nil
  }
}

private final class SystemUrlOpener: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.oxideterm.oxidetermMobile/system",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(SystemUrlOpener(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "openUrl" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let args = call.arguments as? [String: Any],
      let raw = args["url"] as? String,
      let url = URL(string: raw),
      let scheme = url.scheme?.lowercased(),
      scheme == "http" || scheme == "https"
    else {
      result(false)
      return
    }
    DispatchQueue.main.async {
      UIApplication.shared.open(url, options: [:]) { opened in
        result(opened)
      }
    }
  }
}
