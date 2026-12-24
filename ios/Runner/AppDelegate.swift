import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    application.applicationSupportsShakeToEdit = false // Disable shake to undo
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    LiquidGlass.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PipPlugin") {
      PipPlugin.register(with: registrar)
    }
  }
}

enum LiquidGlass {
  /// Without the package: call from your AppDelegate, next to GeneratedPluginRegistrant.
  static func register(with registry: FlutterPluginRegistry) {
    guard let registrar = registry.registrar(forPlugin: "LiquidGlass") else { return }
    register(registrar: registrar)
  }

  static func register(registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger()

    registrar.register(GlassSurfaceFactory(messenger: messenger), withId: "liquid_glass/surface")
    registrar.register(GlassTabBarFactory(messenger: messenger), withId: "liquid_glass/tab_bar")

    let channel = FlutterMethodChannel(name: "liquid_glass/support", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "isSupported" else { return result(FlutterMethodNotImplemented) }
      if #available(iOS 26.0, *) { result(true) } else { result(false) }
    }
    // No need to keep `channel`: the messenger keeps the handler alive.
  }
}

// MARK: - Helpers

private extension UIColor {
  /// Flutter sends colours as 0xAARRGGBB ints (Color.toARGB32()).
  convenience init(argb: Int) {
    let a = CGFloat((argb >> 24) & 0xFF) / 255
    let r = CGFloat((argb >> 16) & 0xFF) / 255
    let g = CGFloat((argb >> 8) & 0xFF) / 255
    let b = CGFloat(argb & 0xFF) / 255
    self.init(red: r, green: g, blue: b, alpha: a)
  }
}

private func cgFloat(_ any: Any?, _ fallback: CGFloat) -> CGFloat {
  (any as? NSNumber).map { CGFloat(truncating: $0) } ?? fallback
}

/// Native views follow the SYSTEM light/dark setting, not your Flutter theme.
/// Flutter tells us which one it is drawing, and we pin the native view to the same.
private func interfaceStyle(_ any: Any?) -> UIUserInterfaceStyle {
  switch any as? String {
  case "dark": return .dark
  case "light": return .light
  default: return .unspecified
  }
}

// MARK: - Glass surface

final class GlassSurfaceFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    GlassSurfaceView(frame: frame, viewId: viewId, args: args as? [String: Any] ?? [:], messenger: messenger)
  }
}

final class GlassSurfaceView: NSObject, FlutterPlatformView {
  private let container: UIView
  private let effectView = UIVisualEffectView(effect: nil)
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: [String: Any], messenger: FlutterBinaryMessenger) {
    container = UIView(frame: frame)
    container.backgroundColor = .clear
    channel = FlutterMethodChannel(name: "liquid_glass/surface_\(viewId)", binaryMessenger: messenger)
    super.init()

    effectView.frame = container.bounds
    effectView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    container.addSubview(effectView)
    apply(args)

    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "update", let a = call.arguments as? [String: Any] else {
        return result(FlutterMethodNotImplemented)
      }
      self?.apply(a)
      result(nil)
    }
  }

  func view() -> UIView { container }

  private func apply(_ a: [String: Any]) {
    container.overrideUserInterfaceStyle = interfaceStyle(a["brightness"])
    let radius = cgFloat(a["radius"], 24)

    if #available(iOS 26.0, *) {
      let glass = UIGlassEffect(style: (a["style"] as? String) == "clear" ? .clear : .regular)
      if let tint = a["tint"] as? Int { glass.tintColor = UIColor(argb: tint) }
      glass.isInteractive = (a["interactive"] as? Bool) ?? false
      effectView.effect = glass
      // On iOS 26 a glass view ignores layer.cornerRadius; its shape comes from cornerConfiguration.
      effectView.cornerConfiguration = (a["capsule"] as? Bool) == true
        ? .capsule()
        : .corners(radius: .fixed(radius))
    } else {
      // The Dart side never creates this view below iOS 26; this only keeps the code safe.
      effectView.effect = UIBlurEffect(style: .systemMaterial)
      effectView.layer.cornerRadius = radius
      effectView.layer.cornerCurve = .continuous
      effectView.clipsToBounds = true
    }
  }
}

// MARK: - Glass tab bar (a real UITabBar)

final class GlassTabBarFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    GlassTabBarView(frame: frame, viewId: viewId, args: args as? [String: Any] ?? [:], messenger: messenger)
  }
}

final class GlassTabBarView: NSObject, FlutterPlatformView, UITabBarDelegate, UIGestureRecognizerDelegate {
  private var repeatCandidate: UITabBarItem?
  private let container: UIView
  private let tabBar = UITabBar()
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, args: [String: Any], messenger: FlutterBinaryMessenger) {
    container = UIView(frame: frame)
    container.backgroundColor = .clear
    channel = FlutterMethodChannel(name: "liquid_glass/tab_bar_\(viewId)", binaryMessenger: messenger)
    super.init()

    tabBar.delegate = self
    let tap = UITapGestureRecognizer(target: self, action: #selector(repeatedTap(_:)))
    tap.cancelsTouchesInView = false
    tap.delegate = self
    tabBar.addGestureRecognizer(tap)
    tabBar.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(tabBar)
    // The Flutter slot is taller than the bar: UIKit draws the glass rim and the lifted lens a few
    // points outside the bar, and Flutter can only show what is inside the platform view.
    // The bar keeps its natural height (stretching it opens a gap between icon and label).
    NSLayoutConstraint.activate([
      tabBar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      tabBar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      tabBar.centerYAnchor.constraint(equalTo: container.centerYAnchor),
    ])

    apply(args)

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "setSelected":
        // Setting selectedItem from code does NOT call the delegate, so there is no echo back to Dart.
        if let i = call.arguments as? Int, let items = self.tabBar.items, items.indices.contains(i) {
          self.tabBar.selectedItem = items[i]
        }
        result(nil)
      case "update":
        if let a = call.arguments as? [String: Any] { self.apply(a) }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { container }

  private func apply(_ a: [String: Any]) {
    container.overrideUserInterfaceStyle = interfaceStyle(a["brightness"])
    tabBar.semanticContentAttribute = (a["rtl"] as? Bool) == true ? .forceRightToLeft : .forceLeftToRight
    if let tint = a["tint"] as? Int { tabBar.tintColor = UIColor(argb: tint) }

    if let raw = a["items"] as? [[String: Any]] {
      let items = raw.enumerated().map { index, item in
        let tabItem = UITabBarItem(title: item["label"] as? String, image: symbol(item["symbol"]), tag: index)
        if item["selectedSymbol"] is String { tabItem.selectedImage = symbol(item["selectedSymbol"]) }
        tabItem.badgeValue = item["badge"] as? String
        return tabItem
      }
      tabBar.setItems(items, animated: false)
    }
    if let i = a["selected"] as? Int, let items = tabBar.items, items.indices.contains(i) {
      tabBar.selectedItem = items[i]
    }
  }

  /// A misspelt or missing SF Symbol name gives nil, and the tab would show no icon at all.
  private func symbol(_ name: Any?) -> UIImage? {
    (name as? String).flatMap { UIImage(systemName: $0) } ?? UIImage(systemName: "circle")
  }

  // Some UIKit versions omit didSelect when the current tab is tapped.
  // Defer until the control has handled the touch so we never refresh twice.
  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    repeatCandidate = nil
    var view = touch.view
    while let current = view, current !== tabBar {
      if let control = current as? UIControl, control.isSelected {
        repeatCandidate = tabBar.selectedItem
        break
      }
      view = current.superview
    }
    return repeatCandidate != nil
  }

  @objc private func repeatedTap(_ tap: UITapGestureRecognizer) {
    DispatchQueue.main.async { [weak self] in
      guard let self, let item = self.repeatCandidate, item === self.tabBar.selectedItem else { return }
      self.repeatCandidate = nil
      self.channel.invokeMethod("onSelected", arguments: item.tag)
    }
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    repeatCandidate = nil
    channel.invokeMethod("onSelected", arguments: item.tag)
  }
}
