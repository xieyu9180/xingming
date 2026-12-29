import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'dashboard_page.dart';
import 'profiles_page.dart';
import 'proxies_page.dart';
import 'self_theme.dart';
import 'tools_page.dart';

/// 星明首页壳：液态玻璃底栏 + 四个自写页面，
/// 功能全部接现有 provider/action，核心与数据层不动。
class SelfHomePage extends ConsumerStatefulWidget {
  const SelfHomePage({super.key});

  @override
  ConsumerState<SelfHomePage> createState() => _SelfHomePageState();
}

class _SelfHomePageState extends ConsumerState<SelfHomePage> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncTrafficFeed();
    });
  }

  /// 只有停在仪表盘时才每秒拉取网速，切到其他页就停掉，省电省 CPU。
  void _syncTrafficFeed() {
    ref
        .read(commonActionProvider.notifier)
        .setTrafficFeed(_tab == 0 ? TrafficFeed.everySecond : TrafficFeed.off);
  }

  void _selectTab(int index) {
    if (index == _tab) return;
    setState(() => _tab = index);
    _syncTrafficFeed();
  }

  @override
  void dispose() {
    ref.read(commonActionProvider.notifier).setTrafficFeed(TrafficFeed.off);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProps = ref.watch(themeSettingProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final brightness = switch (themeProps.themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => platformBrightness,
    };
    final accent = Color(themeProps.primaryColor ?? defaultPrimaryColor);
    final palette = SelfPalette(brightness: brightness, accent: accent);
    const titles = ['星明', '代理', '配置', '工具'];
    return LiquidGlassWidgets.wrap(
      theme: GlassThemeData.ios27(brightness: brightness),
      child: SelfTheme(
        palette: palette,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: palette.background,
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 6),
                    child: Text(
                      titles[_tab],
                      // This context is above SelfTheme, so use the palette
                      // directly instead of SelfTheme.of via selfStyle.
                      style: AppTextStyle.largeTitle
                          .of(context, emphasized: true)
                          .copyWith(color: palette.text),
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _tab,
                      children: [
                        SelfDashboardPage(
                          onOpenProfiles: () => _selectTab(2),
                        ),
                        const SelfProxiesPage(),
                        const SelfProfilesPage(),
                        const SelfToolsPage(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: GlassTabBar.bottom(
                tabs: [
                  GlassTab(
                    icon: GlyphIcon(
                      AppGlyphs.dashboard,
                      size: 24,
                      color: _tab == 0 ? accent : palette.subText,
                    ),
                    label: '仪表盘',
                  ),
                  GlassTab(
                    icon: GlyphIcon(
                      AppGlyphs.proxies,
                      size: 24,
                      color: _tab == 1 ? accent : palette.subText,
                    ),
                    label: '代理',
                  ),
                  GlassTab(
                    icon: GlyphIcon(
                      AppGlyphs.profiles,
                      size: 24,
                      color: _tab == 2 ? accent : palette.subText,
                    ),
                    label: '配置',
                  ),
                  GlassTab(
                    icon: GlyphIcon(
                      AppGlyphs.tools,
                      size: 24,
                      color: _tab == 3 ? accent : palette.subText,
                    ),
                    label: '工具',
                  ),
                ],
                selectedIndex: _tab,
                indicatorColor: accent.withValues(alpha: 0.22),
                onTabSelected: _selectTab,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
