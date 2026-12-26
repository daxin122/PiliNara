import 'package:PiliPlus/common/widgets/main_layout.dart';
import 'package:PiliPlus/glass/dart_glass.dart';
import 'package:PiliPlus/glass/glass_support.dart';
import 'package:PiliPlus/glass/glass_tab_bar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// 0xe163 is just some Material icon (Icons.circle), written raw so the test needs no Material import.
Widget bar(int selected, ValueChanged<int> onSelected) => Directionality(
  textDirection: TextDirection.ltr,
  child: GlassTabBar(
    tabs: const [
      GlassTab(
        label: 'A',
        symbol: 'circle',
        icon: IconData(0xe163, fontFamily: 'MaterialIcons'),
      ),
      GlassTab(
        label: 'B',
        symbol: 'square',
        icon: IconData(0xe163, fontFamily: 'MaterialIcons'),
      ),
    ],
    selected: selected,
    onSelected: onSelected,
  ),
);

void main() {
  testWidgets('without native glass the bar is Dart and taps work', (
    tester,
  ) async {
    GlassSupport.debugNative = false;
    var picked = -1;
    await tester.pumpWidget(bar(0, (i) => picked = i));
    expect(find.byType(UiKitView), findsNothing);
    expect(find.byType(DartGlass), findsOneWidget);
    await tester.tap(find.text('B'));
    expect(picked, 1);
  });

  testWidgets('on iOS 26 the bar is a native view', (tester) async {
    GlassSupport.debugNative = true;
    addTearDown(() {
      GlassSupport.debugNative = false;
    });
    for (final inset in [0.0, 21.0, 34.0]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(padding: EdgeInsets.only(bottom: inset)),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Builder(
              builder: (context) {
                expect(GlassTabBar.coverOf(context), GlassTabBar.slotHeight);
                return bar(0, (_) {});
              },
            ),
          ),
        ),
      );
      final slot = tester.getRect(find.byType(UiKitView));
      expect(slot.height, GlassTabBar.slotHeight);
      expect(slot.bottom, tester.getRect(find.byType(Align).first).bottom);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('main layout switches tabs and its last row clears the bar', (
    tester,
  ) async {
    GlassSupport.debugNative = false;
    var selected = 0;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(bottom: 34)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) => MainLayout(
              glass: true,
              sideBar: null,
              bottomNav: bar(selected, (i) => setState(() => selected = i)),
              body: Builder(
                builder: (context) => ListView.builder(
                  padding: EdgeInsets.only(bottom: MainBarInset.of(context)),
                  itemCount: 50,
                  itemExtent: 48,
                  itemBuilder: (_, index) => Text('Page $selected row $index'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1 row 0'), findsOneWidget);
    await tester.drag(find.byType(Scrollable), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('Page 1 row 49')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(DartGlass)).dy),
    );
  });
}
