import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 星明自己的配色：强调色来自主题设置，深浅色来自主题模式，
/// 页面只读这一份，不再各自拼颜色。
class SelfPalette {
  const SelfPalette({required this.brightness, required this.accent});

  final Brightness brightness;
  final Color accent;

  bool get isDark => brightness == Brightness.dark;

  Color get text => isDark ? const Color(0xFFF5F2F0) : const Color(0xFF1C1B1A);

  Color get subText =>
      isDark ? const Color(0xFFB8B0AC) : const Color(0xFF6E6864);

  Color get faintText =>
      isDark ? const Color(0xFF7E7773) : const Color(0xFFA39C97);

  Color get cardSolid =>
      isDark ? const Color(0xFF211E1D) : const Color(0xFFFFFFFF);

  Color get innerSolid =>
      isDark ? const Color(0xFF2C2826) : const Color(0xFFF1EDEA);

  Color get divider =>
      isDark ? const Color(0x1FFFFFFF) : const Color(0x14000000);

  List<Color> get background => isDark
      ? [
          Color.alphaBlend(
            accent.withValues(alpha: 0.16),
            const Color(0xFF0B0A0A),
          ),
          const Color(0xFF100E0E),
          const Color(0xFF080707),
        ]
      : [
          Color.alphaBlend(
            accent.withValues(alpha: 0.10),
            const Color(0xFFF7F3F0),
          ),
          const Color(0xFFF4F0EC),
          const Color(0xFFEEE8E3),
        ];

  Color get onAccent => const Color(0xFFFFFFFF);
}

class SelfTheme extends InheritedWidget {
  const SelfTheme({super.key, required this.palette, required super.child});

  final SelfPalette palette;

  static SelfPalette of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SelfTheme>();
    assert(scope != null, 'SelfTheme missing');
    return scope!.palette;
  }

  @override
  bool updateShouldNotify(SelfTheme oldWidget) =>
      palette.brightness != oldWidget.palette.brightness ||
      palette.accent != oldWidget.palette.accent;
}

TextStyle selfStyle(
  BuildContext context,
  AppTextStyle style, {
  Color? color,
  bool emphasized = false,
}) {
  final palette = SelfTheme.of(context);
  return style
      .of(context, emphasized: emphasized)
      .copyWith(color: color ?? palette.text);
}

/// 玻璃卡片：仪表盘等展示型卡片用真玻璃，列表型内容用 solid，
/// 避免玻璃套玻璃时内层控件折射被降级。
class SelfCard extends StatelessWidget {
  const SelfCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.solid = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return GlassContainer.card(
      padding: padding,
      color: solid ? palette.cardSolid : null,
      shape: const LiquidRoundedSuperellipse(borderRadius: 28),
      surfaceStyle: solid ? GlassSurfaceStyle.solid : GlassSurfaceStyle.glass,
      // 内容（网速、时长等）频繁刷新时，只重绘内容层，不连带玻璃层。
      child: RepaintBoundary(child: child),
    );
  }
}

class SelfSectionTitle extends StatelessWidget {
  const SelfSectionTitle({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
  });

  final Glyph icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return Row(
      children: [
        GlyphIcon(icon, size: 20, color: palette.subText),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title, style: selfStyle(context, AppTextStyle.headline)),
        ),
        ?trailing,
      ],
    );
  }
}

class SelfChip extends StatelessWidget {
  const SelfChip({super.key, required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    final chipColor = color ?? palette.innerSolid;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: ShapeDecoration(
        color: chipColor,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      child: Text(
        label,
        style: selfStyle(
          context,
          AppTextStyle.footnote,
          color: color == null ? palette.subText : palette.onAccent,
          emphasized: color != null,
        ),
      ),
    );
  }
}

/// 按压反馈的通用点击区，形状走超椭圆。
class SelfTap extends StatelessWidget {
  const SelfTap({
    super.key,
    required this.onTap,
    required this.child,
    this.radius = 20,
    this.color,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: color == null
            ? null
            : ShapeDecoration(
                color: color,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
        child: child,
      ),
    );
  }
}

String flagEmoji(String countryCode) {
  final code = countryCode.trim().toUpperCase();
  if (code.length != 2) return '🌐';
  final units = code.codeUnits;
  if (units.any((unit) => unit < 65 || unit > 90)) return '🌐';
  return String.fromCharCodes([
    0x1F1E6 + units[0] - 65,
    0x1F1E6 + units[1] - 65,
  ]);
}

String formatBytes(num bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var index = 0;
  while (value >= 1024 && index < units.length - 1) {
    value /= 1024;
    index++;
  }
  final text = value >= 100 || index == 0
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
  return '$text ${units[index]}';
}
