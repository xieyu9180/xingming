import 'dart:async';

import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'self_theme.dart';

class SelfProxiesPage extends ConsumerStatefulWidget {
  const SelfProxiesPage({super.key});

  @override
  ConsumerState<SelfProxiesPage> createState() => _SelfProxiesPageState();
}

class _SelfProxiesPageState extends ConsumerState<SelfProxiesPage> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _expandedGroup;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    final groups = ref.watch(visibleGroupsStateProvider).value;
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final group in groups)
        if (query.isEmpty ||
            group.name.toLowerCase().contains(query) ||
            group.all.any((proxy) => proxy.name.toLowerCase().contains(query)))
          group,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
      children: [
        GlassTextField(
          controller: _searchController,
          placeholder: '搜索节点或分组',
          autocorrect: false,
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 16),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 80),
            child: Center(
              child: Text(
                groups.isEmpty ? '还没有节点，先添加订阅并连接' : '没有匹配的节点',
                style: selfStyle(
                  context,
                  AppTextStyle.body,
                  color: palette.subText,
                ),
              ),
            ),
          )
        else
          for (final group in shown) ...[
            _GroupCard(
              group: group,
              query: query,
              expanded: _expandedGroup == group.name || query.isNotEmpty,
              onToggle: () => setState(() {
                _expandedGroup = _expandedGroup == group.name
                    ? null
                    : group.name;
              }),
            ),
            const SizedBox(height: 14),
          ],
      ],
    );
  }
}

class _GroupCard extends ConsumerWidget {
  const _GroupCard({
    required this.group,
    required this.query,
    required this.expanded,
    required this.onToggle,
  });

  final Group group;
  final String query;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final selected = ref.watch(selectedProxyNameProvider(group.name));
    final proxies = [
      for (final proxy in group.all)
        if (query.isEmpty || proxy.name.toLowerCase().contains(query)) proxy,
    ];
    return SelfCard(
      solid: true,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelfTap(
            onTap: onToggle,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: selfStyle(context, AppTextStyle.headline),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        selected == null || selected.isEmpty
                            ? '${group.all.length} 个节点'
                            : '当前：$selected',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: selfStyle(
                          context,
                          AppTextStyle.footnote,
                          color: palette.subText,
                        ),
                      ),
                    ],
                  ),
                ),
                SelfTap(
                  radius: 999,
                  color: palette.innerSolid,
                  onTap: () => unawaited(
                    ref
                        .read(proxiesActionProvider.notifier)
                        .delayTest(group.all),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Text(
                      '测速',
                      style: selfStyle(
                        context,
                        AppTextStyle.footnote,
                        color: palette.accent,
                        emphasized: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GlyphIcon(
                  expanded ? AppGlyphs.chevronUp : AppGlyphs.chevronDown,
                  size: 18,
                  color: palette.faintText,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 12),
            Container(height: 1, color: palette.divider),
            for (final proxy in proxies)
              _ProxyRow(
                groupName: group.name,
                proxy: proxy,
                selected: proxy.name == selected,
              ),
          ],
        ],
      ),
    );
  }
}

class _ProxyRow extends ConsumerWidget {
  const _ProxyRow({
    required this.groupName,
    required this.proxy,
    required this.selected,
  });

  final String groupName;
  final Proxy proxy;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final delay = ref.watch(delayProvider(proxyName: proxy.name));
    return SelfTap(
      radius: 16,
      color: selected ? palette.accent.withValues(alpha: 0.14) : null,
      onTap: () => unawaited(
        ref
            .read(proxiesActionProvider.notifier)
            .changeProxy(groupName: groupName, proxyName: proxy.name),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    proxy.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: selfStyle(
                      context,
                      AppTextStyle.body,
                      color: selected ? palette.accent : palette.text,
                      emphasized: selected,
                    ),
                  ),
                  Text(
                    proxy.type,
                    maxLines: 1,
                    style: selfStyle(
                      context,
                      AppTextStyle.caption1,
                      color: palette.faintText,
                    ),
                  ),
                ],
              ),
            ),
            if (delay != null)
              Text(
                delay < 0 ? '超时' : '$delay ms',
                style: selfStyle(
                  context,
                  AppTextStyle.footnote,
                  color: _delayColor(delay, palette),
                  emphasized: true,
                ),
              ),
            if (selected) ...[
              const SizedBox(width: 8),
              GlyphIcon(AppGlyphs.check, size: 18, color: palette.accent),
            ],
          ],
        ),
      ),
    );
  }

  Color _delayColor(int delay, SelfPalette palette) {
    if (delay < 0) return const Color(0xFFFF453A);
    if (delay < 200) return const Color(0xFF34C759);
    if (delay < 500) return const Color(0xFFFF9F0A);
    return const Color(0xFFFF453A);
  }
}
