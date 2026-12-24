import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:PiliPlus/glass/dart_glass.dart';
import 'package:PiliPlus/glass/glass_support.dart';

enum GlassStyle { regular, clear }

/// A glass panel. On iOS 26 it is Apple's `UIGlassEffect`, everywhere else [DartGlass].
///
/// The [child] is drawn by Flutter ON TOP of the native glass, so text and buttons stay Flutter widgets.
/// Screens never need to know which of the two they got.
class GlassSurface extends StatefulWidget {
  const GlassSurface({
    super.key,
    this.child,
    this.radius = 24,
    this.capsule = false,
    this.style = GlassStyle.regular,
    this.tint,
    this.interactive = false,
    this.forceDart = false,
    this.padding = EdgeInsets.zero,
    this.brightness,
  });

  final Widget? child;
  final double radius;
  final bool capsule;
  final GlassStyle style;
  final Color? tint;

  /// Apple's press-lift and stretch. Touches inside the glass then go to UIKit, so use it on glass
  /// that has no Flutter buttons on top.
  final bool interactive;

  /// Draw the Dart fallback even where native glass exists (for a side-by-side comparison, say).
  final bool forceDart;
  final EdgeInsetsGeometry padding;

  /// Light or dark glass. Native views follow the SYSTEM setting unless told otherwise, so pass your
  /// app's theme brightness here. Defaults to the system setting.
  final Brightness? brightness;

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends State<GlassSurface> {
  MethodChannel? _channel;
  Map<String, Object?>? _sent;
  Map<String, Object?>? _created;

  bool get _native => GlassSupport.native && !widget.forceDart;

  Map<String, Object?> _params(Brightness brightness) => {
    'radius': widget.radius,
    'capsule': widget.capsule,
    'style': widget.style.name,
    'tint': widget.tint?.toARGB32(),
    'interactive': widget.interactive,
    'brightness': brightness.name,
  };

  /// Push changes to the existing native view instead of rebuilding it, and only when something changed.
  void _push() {
    final params = _params(_brightness);
    if (_channel == null || mapEquals(params, _sent)) return;
    _sent = params;
    _channel!.invokeMethod('update', params);
  }

  @override
  void didUpdateWidget(GlassSurface old) {
    super.didUpdateWidget(old);
    _push();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _push();
  }

  Brightness get _brightness =>
      widget.brightness ?? MediaQuery.platformBrightnessOf(context);

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: widget.padding,
      child: widget.child ?? const SizedBox.expand(),
    );

    if (!_native) {
      _channel =
          null; // a new native view will be created with fresh parameters
      _created = null;
      _sent = null;
      return LayoutBuilder(
        builder: (context, box) {
          final radius = widget.capsule && box.hasBoundedHeight
              ? box.maxHeight / 2
              : widget.radius;
          return DartGlass(
            radius: radius,
            tint: widget.tint,
            dark: _brightness == Brightness.dark,
            blur: widget.style == GlassStyle.clear ? 6 : 18,
            child: content,
          );
        },
      );
    }

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: UiKitView(
            viewType: 'liquid_glass/surface',
            creationParams: _created ??= _params(_brightness),
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: (id) {
              _channel = MethodChannel('liquid_glass/surface_$id');
              _sent = _created;
              _push(); // anything that changed between creating the view and now
            },
            // Interactive glass needs the touches; a plain panel lets Flutter keep them.
            gestureRecognizers: widget.interactive
                ? const <Factory<OneSequenceGestureRecognizer>>{
                    Factory<OneSequenceGestureRecognizer>(
                      EagerGestureRecognizer.new,
                    ),
                  }
                : const <Factory<OneSequenceGestureRecognizer>>{},
            hitTestBehavior: widget.interactive
                ? PlatformViewHitTestBehavior.opaque
                : PlatformViewHitTestBehavior.transparent,
          ),
        ),
        content,
      ],
    );
  }
}
