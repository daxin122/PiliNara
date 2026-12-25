import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:material_ui/material_ui.dart' show Badge;

import 'package:PiliPlus/glass/dart_glass.dart';
import 'package:PiliPlus/glass/glass_support.dart';

@immutable
class GlassTab {
  const GlassTab({
    required this.label,
    required this.symbol,
    required this.icon,
    this.selectedSymbol,
    this.selectedIcon,
    this.badge,
  });

  final String label;

  /// Null hides the badge. An empty string displays an unread dot.
  final String? badge;

  /// SF Symbol name for the native bar, e.g. "square.grid.2x2". Check names in Apple's SF Symbols app;
  /// an unknown name shows a plain circle.
  final String symbol;

  /// Icon for the Dart bar.
  final IconData icon;

  /// Optional icons for the selected tab (e.g. "star.fill" / Icons.star).
  final String? selectedSymbol;
  final IconData? selectedIcon;

  // Compared by value, so tabs built with localized (non-const) labels don't resend the bar on every rebuild.
  @override
  bool operator ==(Object other) =>
      other is GlassTab &&
      other.label == label &&
      other.badge == badge &&
      other.symbol == symbol &&
      other.icon == icon &&
      other.selectedSymbol == selectedSymbol &&
      other.selectedIcon == selectedIcon;

  @override
  int get hashCode =>
      Object.hash(badge, label, symbol, icon, selectedSymbol, selectedIcon);
}

/// The bottom tab bar. On iOS 26 it is a real `UITabBar` (Apple draws the glass, the lens and the
/// spring); everywhere else a Dart bar on [DartGlass].
class GlassTabBar extends StatefulWidget {
  const GlassTabBar({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    this.tint = const Color(0xFF0A84FF),
    this.forceDart = false,
    this.brightness,
  });

  final List<GlassTab> tabs;
  final int selected;
  final ValueChanged<int> onSelected;
  final Color tint;
  final bool forceDart;

  /// Your app's light/dark (native views otherwise follow the system setting).
  final Brightness? brightness;

  /// Height of the Flutter slot that holds the native bar. It is deliberately TALLER than the bar
  /// (about 62 pt on iOS 26): UIKit draws the rim and the lifted lens outside the bar's bounds, and
  /// anything outside the platform view is cut off.
  static const double slotHeight = 96;

  /// Height of the Dart bar.
  static const double dartBarHeight = 64;

  /// How much of the bottom of the page the bar covers: use it as the bottom padding of scrolling pages.
  /// Pass the same [forceDart] you give the bar.
  static double coverOf(BuildContext context, {bool forceDart = false}) {
    final native = GlassSupport.native && !forceDart;
    return (native ? slotHeight : dartBarHeight) + _bottomGap(context, native);
  }

  static double _bottomGap(BuildContext context, bool native) {
    final safe = MediaQuery.paddingOf(context).bottom;
    if (!native && (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS)) {
      return safe > 0 ? safe : 16;
    }
    // An iPhone with a 34 pt safe area leaves 18 pt below the visible pill.
    // UIKit centers its ~62 pt bar in a 96 pt slot, already leaving 17 pt.
    final gap = (safe - 16).clamp(18.0, double.infinity).toDouble();
    return native ? gap - (slotHeight - 62) / 2 : gap;
  }

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar> {
  MethodChannel? _channel;

  bool get _native => GlassSupport.native && !widget.forceDart;

  Map<String, Object?> _params(BuildContext context) => {
    'items': [
      for (final t in widget.tabs)
        {
          'label': t.label,
          if (t.badge != null) 'badge': t.badge,
          'symbol': t.symbol,
          if (t.selectedSymbol != null) 'selectedSymbol': t.selectedSymbol,
        },
    ],
    'selected': widget.selected,
    'tint': widget.tint.toARGB32(),
    'rtl': Directionality.of(context) == TextDirection.rtl,
    'brightness':
        (widget.brightness ?? MediaQuery.platformBrightnessOf(context)).name,
  };

  /// What the native bar was last told, so it is only told again when something it shows changed
  /// (a rotation or a safe-area change must not reset UIKit's animations).
  String? _sentLook;
  int? _sentSelected;

  void _attach(int id) {
    _channel = MethodChannel('liquid_glass/tab_bar_$id')
      ..setMethodCallHandler((call) async {
        if (call.method == 'onSelected' && call.arguments is int) {
          _sentSelected = call.arguments as int; // the bar already shows it
          widget.onSelected(call.arguments as int);
        }
      });
    _sentLook = _look(_creationParams!);
    _sentSelected = _creationParams!['selected'] as int;
    _push(); // anything that changed between creating the view and now
  }

  Map<String, Object?>? _creationParams;

  /// The native view is gone (fallback shown); a new one will be created with fresh parameters.
  void _forgetNativeView() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    _creationParams = null;
  }

  static String _look(Map<String, Object?> p) =>
      jsonEncode({...p}..remove('selected'));

  void _push() {
    final channel = _channel;
    if (channel == null || !mounted) return;
    final params = _params(context);
    final look = _look(params);
    if (look != _sentLook) {
      _sentLook = look;
      _sentSelected = widget.selected;
      channel.invokeMethod('update', params);
    } else if (widget.selected != _sentSelected) {
      // Selecting from code does not call UITabBarDelegate, so this never echoes back.
      _sentSelected = widget.selected;
      channel.invokeMethod('setSelected', widget.selected);
    }
  }

  @override
  void didUpdateWidget(GlassTabBar old) {
    super.didUpdateWidget(old);
    _push();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _push(); // language direction or light/dark may have changed
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = GlassTabBar._bottomGap(context, _native);

    if (!_native) {
      _forgetNativeView();
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, bottom),
        child: _DartTabBar(
          tabs: widget.tabs,
          selected: widget.selected,
          onSelected: widget.onSelected,
          tint: widget.tint,
          dark:
              (widget.brightness ?? MediaQuery.platformBrightnessOf(context)) ==
              Brightness.dark,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: GlassTabBar.slotHeight,
        child: UiKitView(
          viewType: 'liquid_glass/tab_bar',
          creationParams: _creationParams ??= _params(context),
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _attach,
          // Touches inside the slot belong to UIKit (the lens follows the finger while dragging).
          gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
          },
        ),
      ),
    );
  }
}

class _DartTabBar extends StatelessWidget {
  const _DartTabBar({
    required this.tabs,
    required this.selected,
    required this.onSelected,
    required this.tint,
    required this.dark,
  });

  final List<GlassTab> tabs;
  final int selected;
  final ValueChanged<int> onSelected;
  final Color tint;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final idle = dark ? const Color(0xFFEBEBF5) : const Color(0xFF1C1C1E);

    return SizedBox(
      height: GlassTabBar.dartBarHeight,
      child: DartGlass(
        radius: 32,
        dark: dark,
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == selected,
                  button: true,
                  label: tabs[i].label,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        color: i == selected
                            ? (dark
                                  ? const Color(0x33FFFFFF)
                                  : const Color(0x1A000000))
                            : const Color(0x00000000),
                      ),
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Badge(
                              isLabelVisible: tabs[i].badge != null,
                              label: (tabs[i].badge ?? '').isEmpty
                                  ? null
                                  : Text(tabs[i].badge!),
                              child: Icon(
                                i == selected
                                    ? (tabs[i].selectedIcon ?? tabs[i].icon)
                                    : tabs[i].icon,
                                size: 22,
                                color: i == selected ? tint : idle,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tabs[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: i == selected ? tint : idle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
