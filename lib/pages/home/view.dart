import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/glass/glass_surface.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/home/controller.dart';
import 'package:PiliPlus/pages/home/home_preview_scope.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.preview = false});

  final bool preview;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends CommonPageState<HomePage>
    with AutomaticKeepAliveClientMixin {
  late ColorScheme _colorScheme;
  final _homeController = Get.putOrFind(HomeController.new);
  final _mainController = Get.find<MainController>();

  @override
  bool get needsCorrection => _homeController.hideTopBar;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _colorScheme = ColorScheme.of(context);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final search =
        !_mainController.useSideBar && MediaQuery.isPortraitOf(context);
    final tabs = _homeController.tabs;
    final hasTabs = tabs.length > 1;
    final height = (search ? Style.topBarHeight : 0.0) + (hasTabs ? 54.0 : 6.0);
    return HomePreviewScope(
      enabled: widget.preview,
      headerHeight: height,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: onBuild(
              tabBarView(
                controller: _homeController.tabController,
                children: [
                  for (final tab in tabs)
                    if (tab == .rcmd || tab == .hot)
                      tab.page
                    else
                      Padding(
                        padding: EdgeInsets.only(top: height),
                        child: tab.page,
                      ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Column(
              children: [
                if (search) customAppBar(),
                if (hasTabs)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                    child: SizedBox(
                      height: 42,
                      child: _glass(
                        TabBar(
                          controller: _homeController.tabController,
                          tabs: [for (final tab in tabs) Tab(text: tab.label)],
                          isScrollable: true,
                          tabAlignment: TabAlignment.center,
                          dividerHeight: 0,
                          indicatorSize: TabBarIndicatorSize.tab,
                          indicatorPadding: const EdgeInsets.all(4),
                          indicator: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            color: _colorScheme.onSurface.withValues(
                              alpha: 0.12,
                            ),
                          ),
                          labelColor: _colorScheme.primary,
                          unselectedLabelColor: _colorScheme.onSurface,
                          splashBorderRadius: BorderRadius.circular(22),
                          onTap: (_) {
                            feedBack();
                            if (!_homeController
                                .tabController
                                .indexIsChanging) {
                              if (Pref.enableCurrentPageRefresh) {
                                _homeController.toTopAndRefresh();
                              } else {
                                _homeController.animateToTop();
                              }
                            }
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _glass(Widget child) => GlassSurface(
    brightness: _colorScheme.brightness,
    capsule: true,
    child: Material(type: MaterialType.transparency, child: child),
  );

  Widget customAppBar() {
    final bar = SizedBox(
      height: Style.topBarHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
        child: Row(
          children: [
            Expanded(child: _glass(searchBar())),
            const SizedBox(width: 8),
            _glass(
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    msgBadge(_mainController),
                    userAvatar(
                      colorScheme: _colorScheme,
                      mainController: _mainController,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!_homeController.hideTopBar) return bar;

    // Slide the full-size platform views together, without resizing the glass.
    Widget reveal(double fraction) => ClipRect(
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: fraction,
        child: bar,
      ),
    );
    if (_mainController.barOffset case final offset?) {
      return Obx(() => reveal(1 - offset.value / Style.topBarHeight));
    }
    if (_homeController.showTopBar case final visible?) {
      return Obx(
        () => TweenAnimationBuilder<double>(
          tween: Tween(end: visible.value ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOutCubicEmphasized,
          builder: (_, value, _) => reveal(value),
        ),
      );
    }
    return bar;
  }

  Widget searchBar() {
    const borderRadius = BorderRadius.all(Radius.circular(25));
    return SizedBox(
      height: 44,
      child: InkWell(
        borderRadius: borderRadius,
        splashColor: _colorScheme.primaryContainer.withValues(alpha: 0.3),
        onTap: () => Get.toNamed(
          '/search',
          parameters: _homeController.enableSearchWord
              ? {'hintText': _homeController.defaultSearch.value}
              : null,
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(
              Icons.search_outlined,
              color: _colorScheme.onSecondaryContainer,
              semanticLabel: '搜索',
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Obx(
                () => Text(
                  _homeController.defaultSearch.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _colorScheme.onSurfaceVariant),
                ),
              ),
            ),
            const SizedBox(width: 5),
          ],
        ),
      ),
    );
  }
}

Widget userAvatar({
  required ColorScheme colorScheme,
  required MainController mainController,
}) {
  return Semantics(
    label: "我的",
    child: Obx(() {
      if (mainController.accountService.isLogin.value) {
        return Stack(
          clipBehavior: .none,
          children: [
            NetworkImgLayer(
              type: .avatar,
              width: 34,
              height: 34,
              src: mainController.accountService.face.value,
            ),
            Positioned.fill(
              child: Material(
                type: .transparency,
                child: InkWell(
                  onTap: mainController.toMinePage,
                  splashColor: colorScheme.primaryContainer.withValues(
                    alpha: 0.3,
                  ),
                  customBorder: const CircleBorder(),
                ),
              ),
            ),
            Positioned(
              right: -4,
              bottom: -4,
              child: Obx(
                () => MineController.anonymity.value
                    ? IgnorePointer(
                        child: Container(
                          padding: const .all(2),
                          decoration: BoxDecoration(
                            shape: .circle,
                            color: colorScheme.secondaryContainer,
                          ),
                          child: Icon(
                            size: 14,
                            MdiIcons.incognito,
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        );
      }
      return SizedBox(
        width: 38,
        height: 38,
        child: IconButton(
          tooltip: '点击登录',
          style: IconButton.styleFrom(
            padding: .zero,
            backgroundColor: colorScheme.onInverseSurface,
          ),
          onPressed: mainController.toMinePage,
          icon: Icon(
            Icons.person_rounded,
            size: 22,
            color: colorScheme.primary,
          ),
        ),
      );
    }),
  );
}

Widget msgBadge(MainController mainController) {
  return Obx(() {
    if (mainController.accountService.isLogin.value) {
      final count = mainController.msgUnReadCount.value;
      final isNumBadge = mainController.msgBadgeMode == .number;
      return IconButton(
        tooltip: '消息',
        onPressed: () {
          mainController
            ..clearUnreadMsg()
            ..lastCheckUnreadAt = DateTime.now().millisecondsSinceEpoch;
          Get.toNamed('/whisper');
        },
        icon: Badge(
          isLabelVisible:
              mainController.msgBadgeMode != .hidden && count != null,
          alignment: isNumBadge
              ? const Alignment(0.0, -0.85)
              : const Alignment(1.0, -0.85),
          label: isNumBadge && count != null ? Text(count) : null,
          child: const Icon(Icons.notifications_none),
        ),
      );
    }
    return const SizedBox.shrink();
  });
}
