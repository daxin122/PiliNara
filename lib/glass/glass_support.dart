import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Decides, in ONE place, whether this device draws Apple's own glass.
///
/// `Platform.isIOS` is not enough: below iOS 26 a UITabBar draws the old opaque bar and
/// `UIGlassEffect` does not exist. So we ask the native side once, at startup.
class GlassSupport {
  GlassSupport._();

  static const _channel = MethodChannel('liquid_glass/support');
  static bool _native = false;

  /// True on iOS 26+ (the app must also be built with the iOS 26 SDK, i.e. Xcode 26).
  static bool get native => _native;

  /// Call once before `runApp`. Safe on every platform.
  static Future<void> probe() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      _native = await _channel.invokeMethod<bool>('isSupported') ?? false;
    } on MissingPluginException {
      _native = false; // widget tests, or the native code was not registered
    } on PlatformException {
      _native = false;
    }
  }

  /// For tests. (To show the fallback on purpose, pass `forceDart: true` to the widgets instead.)
  @visibleForTesting
  static set debugNative(bool value) => _native = value;
}
