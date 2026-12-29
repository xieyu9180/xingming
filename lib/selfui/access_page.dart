import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'self_theme.dart';

/// 分应用代理：全体代理，或只让勾选的应用走代理（白名单）。
class SelfAccessPage extends ConsumerStatefulWidget {
  const SelfAccessPage({super.key, required this.palette});

  final SelfPalette palette;

  @override
  ConsumerState<SelfAccessPage> createState() => _SelfAccessPageState();
}

class _SelfAccessPageState extends ConsumerState<SelfAccessPage> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _loading = true;
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPackages());
  }

  /// 读取已安装应用；部分国产系统（HyperOS/MIUI、ColorOS 等）需要先授予
  /// “读取应用列表”权限，否则系统只返回空列表。
  Future<void> _loadPackages({bool request = true}) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _permissionDenied = false;
    });
    final system = ref.read(systemActionProvider.notifier);
    var granted = true;
    try {
      granted = await system.isInstalledAppsPermissionGranted();
      if (!granted && request) {
        granted = await system.requestInstalledAppsPermission();
      }
      await system.getPackages();
    } catch (_) {
      // 读取失败时保持空列表，下面按权限状态给出提示。
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _permissionDenied = !granted && ref.read(packagesProvider).isEmpty;
    });
  }

  bool _smartSelecting = false;

  /// 智能选择（移植自 FlClash 访问控制）：识别国内应用，白名单里只勾选
  /// 国外应用走代理；不在当前列表里的已选项原样保留。
  Future<void> _smartSelect() async {
    final packages = ref.read(packagesProvider);
    if (packages.isEmpty || _smartSelecting) return;
    setState(() => _smartSelecting = true);
    List<String> chinaNames = const [];
    try {
      chinaNames = await ref
          .read(systemActionProvider.notifier)
          .getChinaPackageNames();
    } catch (_) {
      if (mounted) setState(() => _smartSelecting = false);
      return;
    }
    if (!mounted) return;
    final china = chinaNames.toSet();
    final visible = {
      for (final package in packages)
        if (!package.system) package.packageName,
    };
    ref.read(accessControlStateProvider.notifier).update((state) {
      final hidden = state.acceptList.where((name) => !visible.contains(name));
      return state.copyWith(
        enable: true,
        mode: AccessControlMode.acceptSelected,
        acceptList: [
          ...hidden,
          ...visible.where((name) => !china.contains(name)),
        ],
      );
    });
    setState(() => _smartSelecting = false);
  }

  Future<void> _openSettings() async {
    await ref.read(systemActionProvider.notifier).openAppSettings();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setWhitelist(bool whitelist) {
    ref.read(accessControlStateProvider.notifier).update((state) {
      return state.copyWith(
        enable: whitelist,
        mode: AccessControlMode.acceptSelected,
      );
    });
  }

  void _save() {
    final draft = ref.read(accessControlStateProvider);
    final sorted = [...draft.acceptList]..sort();
    ref
        .read(vpnSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            accessControlProps: draft.copyWith(acceptList: sorted),
          ),
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return LiquidGlassWidgets.wrap(
      theme: GlassThemeData.ios27(brightness: widget.palette.brightness),
      child: SelfTheme(
        palette: widget.palette,
        child: Builder(builder: (context) => _buildPage(context)),
      ),
    );
  }

  Widget _buildPage(BuildContext context) {
    final palette = widget.palette;
    final draft = ref.watch(accessControlStateProvider);
    final whitelist =
        draft.enable && draft.mode == AccessControlMode.acceptSelected;
    final selected = draft.acceptList.toSet();
    final packages = ref.watch(packagesProvider);
    final query = _query.trim().toLowerCase();
    final shown =
        [
          for (final package in packages)
            if (!package.system &&
                (query.isEmpty ||
                    package.label.toLowerCase().contains(query) ||
                    package.packageName.toLowerCase().contains(query)))
              package,
        ]..sort((a, b) {
          final aSelected = selected.contains(a.packageName);
          final bSelected = selected.contains(b.packageName);
          if (aSelected != bSelected) return aSelected ? -1 : 1;
          return a.label.compareTo(b.label);
        });
    return ColoredBox(
      color: palette.isDark ? const Color(0xFF100E0E) : const Color(0xFFF4F0EC),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
              child: Row(
                children: [
                  SelfTap(
                    radius: 999,
                    onTap: () => Navigator.of(context).pop(),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: GlyphIcon(
                        AppGlyphs.chevronBack,
                        size: 22,
                        color: palette.text,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '分应用代理',
                      style: selfStyle(
                        context,
                        AppTextStyle.title3,
                        emphasized: true,
                      ),
                    ),
                  ),
                  SelfTap(
                    radius: 999,
                    color: palette.accent,
                    onTap: _save,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 9,
                      ),
                      child: Text(
                        '保存',
                        style: selfStyle(
                          context,
                          AppTextStyle.subheadline,
                          color: palette.onAccent,
                          emphasized: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: '全体代理'),
                  GlassSegment(label: '白名单'),
                ],
                selectedIndex: whitelist ? 1 : 0,
                activeSelectedColor: palette.accent,
                onSegmentSelected: (index) => _setWhitelist(index == 1),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  whitelist ? '只有勾选的应用走代理，已选 ${selected.length} 个' : '所有应用都走代理',
                  style: selfStyle(
                    context,
                    AppTextStyle.footnote,
                    color: palette.subText,
                  ),
                ),
              ),
            ),
            if (whitelist) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: GlassTextField(
                        controller: _searchController,
                        placeholder: '搜索应用',
                        autocorrect: false,
                        onChanged: (value) => setState(() => _query = value),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SelfTap(
                      radius: 999,
                      color: palette.innerSolid,
                      onTap: packages.isEmpty ? null : _smartSelect,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Text(
                          _smartSelecting ? '识别中…' : '智能选择',
                          style: selfStyle(
                            context,
                            AppTextStyle.subheadline,
                            color: palette.accent,
                            emphasized: true,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _permissionDenied
                    ? _buildPermissionHint(context)
                    : shown.isEmpty
                    ? Center(
                        child: Text(
                          _loading
                              ? '正在读取应用列表…'
                              : packages.isEmpty
                              ? '没有读到应用，返回后重新进入再试'
                              : '没有匹配的应用',
                          style: selfStyle(
                            context,
                            AppTextStyle.body,
                            color: palette.subText,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                        itemCount: shown.length,
                        itemBuilder: (context, index) {
                          final package = shown[index];
                          return _PackageRow(
                            package: package,
                            selected: selected.contains(package.packageName),
                          );
                        },
                      ),
              ),
            ] else
              const Spacer(),
          ],
        ),
      ),
    );
  }
  Widget _buildPermissionHint(BuildContext context) {
    final palette = widget.palette;
    Widget button(String label, VoidCallback onTap, {bool primary = false}) {
      return SelfTap(
        radius: 999,
        color: primary ? palette.accent : palette.innerSolid,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Text(
            label,
            style: selfStyle(
              context,
              AppTextStyle.subheadline,
              color: primary ? palette.onAccent : palette.text,
              emphasized: true,
            ),
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '需要“读取应用列表”权限才能选择应用。\n'
              '如果没有弹出授权框，请到 设置 → 应用 → 本应用 → 权限 里打开“获取应用列表”。',
              textAlign: TextAlign.center,
              style: selfStyle(context, AppTextStyle.body, color: palette.subText),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                button('去设置', _openSettings),
                const SizedBox(width: 12),
                button('重新读取', () => _loadPackages(), primary: true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PackageRow extends ConsumerWidget {
  const _PackageRow({required this.package, required this.selected});

  final Package package;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    return SelfTap(
      radius: 18,
      color: selected ? palette.accent.withValues(alpha: 0.12) : null,
      onTap: () {
        ref.read(accessControlStateProvider.notifier).update((state) {
          final next = {...state.acceptList};
          if (selected) {
            next.remove(package.packageName);
          } else {
            next.add(package.packageName);
          }
          return state.copyWith(acceptList: next.toList());
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            PackageIcon(packageName: package.packageName, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    package.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: selfStyle(context, AppTextStyle.body),
                  ),
                  Text(
                    package.packageName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: selfStyle(
                      context,
                      AppTextStyle.caption1,
                      color: palette.faintText,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 26,
              height: 26,
              decoration: ShapeDecoration(
                color: selected ? palette.accent : palette.innerSolid,
                shape: const CircleBorder(),
              ),
              child: selected
                  ? Center(
                      child: GlyphIcon(
                        AppGlyphs.check,
                        size: 15,
                        color: palette.onAccent,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
