import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'access_page.dart';
import 'self_theme.dart';

class SelfToolsPage extends ConsumerWidget {
  const SelfToolsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final themeProps = ref.watch(themeSettingProvider);
    final vpn = ref.watch(vpnSettingProvider);
    final access = vpn.accessControlProps;
    final whitelist =
        access.enable && access.mode == AccessControlMode.acceptSelected;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
      children: [
        SelfCard(
          solid: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SelfSectionTitle(icon: AppGlyphs.tools, title: '外观'),
              const SizedBox(height: 18),
              Text(
                '主题色',
                style: selfStyle(
                  context,
                  AppTextStyle.subheadline,
                  color: palette.subText,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final value in _themeColors)
                    _ColorDot(
                      color: Color(value),
                      selected:
                          (themeProps.primaryColor ?? defaultPrimaryColor) ==
                          value,
                      onTap: () => ref
                          .read(themeSettingProvider.notifier)
                          .update(
                            (state) => state.copyWith(primaryColor: value),
                          ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                '深浅色',
                style: selfStyle(
                  context,
                  AppTextStyle.subheadline,
                  color: palette.subText,
                ),
              ),
              const SizedBox(height: 12),
              GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: '自动'),
                  GlassSegment(label: '浅色'),
                  GlassSegment(label: '深色'),
                ],
                selectedIndex: switch (themeProps.themeMode) {
                  ThemeMode.system => 0,
                  ThemeMode.light => 1,
                  ThemeMode.dark => 2,
                },
                activeSelectedColor: palette.accent,
                onSegmentSelected: (index) => ref
                    .read(themeSettingProvider.notifier)
                    .update(
                      (state) => state.copyWith(
                        themeMode: switch (index) {
                          1 => ThemeMode.light,
                          2 => ThemeMode.dark,
                          _ => ThemeMode.system,
                        },
                      ),
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SelfCard(
          solid: true,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Column(
            children: [
              _NavRow(
                icon: AppGlyphs.proxies,
                title: '分应用代理',
                subtitle: whitelist
                    ? '白名单 · 已选 ${access.acceptList.length} 个应用'
                    : '全体代理',
                onTap: () => Navigator.of(context).push(
                  PageRouteBuilder<void>(
                    pageBuilder: (context, animation, secondaryAnimation) =>
                        SelfAccessPage(palette: palette),
                    transitionsBuilder:
                        (context, animation, secondaryAnimation, child) {
                          return FadeTransition(
                            opacity: animation,
                            child: child,
                          );
                        },
                  ),
                ),
              ),
              Container(height: 1, color: palette.divider),
              _SwitchRow(
                title: 'IPv6',
                subtitle: '允许 IPv6 流量走代理',
                value: vpn.ipv6,
                onChanged: (value) => ref
                    .read(vpnSettingProvider.notifier)
                    .update((state) => state.copyWith(ipv6: value)),
              ),
              Container(height: 1, color: palette.divider),
              _SwitchRow(
                title: '允许绕过',
                subtitle: '应用可绕过 VPN 直连',
                value: vpn.allowBypass,
                onChanged: (value) => ref
                    .read(vpnSettingProvider.notifier)
                    .update((state) => state.copyWith(allowBypass: value)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            '星明 · 自用代理',
            style: selfStyle(
              context,
              AppTextStyle.footnote,
              color: palette.faintText,
            ),
          ),
        ),
      ],
    );
  }
}

const _themeColors = [
  defaultPrimaryColor,
  0xFF007AFF,
  0xFF5E5CE6,
  0xFFCB30E0,
  0xFFFF2D55,
  0xFFFF8D28,
  0xFFFFCC00,
  0xFF34C759,
  0xFF00C7BE,
  0xFF8E8E93,
];

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: ShapeDecoration(
          color: color,
          shape: CircleBorder(
            side: selected
                ? BorderSide(color: palette.text, width: 3)
                : BorderSide.none,
          ),
          shadows: [
            BoxShadow(
              color: color.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: selected
            ? Center(
                child: GlyphIcon(
                  AppGlyphs.check,
                  size: 18,
                  color: palette.onAccent,
                ),
              )
            : null,
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Glyph icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return SelfTap(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            GlyphIcon(icon, size: 22, color: palette.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: selfStyle(context, AppTextStyle.body)),
                  Text(
                    subtitle,
                    style: selfStyle(
                      context,
                      AppTextStyle.footnote,
                      color: palette.subText,
                    ),
                  ),
                ],
              ),
            ),
            GlyphIcon(
              AppGlyphs.chevronForward,
              size: 18,
              color: palette.faintText,
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: selfStyle(context, AppTextStyle.body)),
                Text(
                  subtitle,
                  style: selfStyle(
                    context,
                    AppTextStyle.footnote,
                    color: palette.subText,
                  ),
                ),
              ],
            ),
          ),
          GlassSwitch(
            value: value,
            activeColor: palette.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
