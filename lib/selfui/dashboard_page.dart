import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/service_probe.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'self_theme.dart';

class SelfDashboardPage extends ConsumerStatefulWidget {
  const SelfDashboardPage({super.key, required this.onOpenProfiles});

  final VoidCallback onOpenProfiles;

  @override
  ConsumerState<SelfDashboardPage> createState() => _SelfDashboardPageState();
}

class _SelfDashboardPageState extends ConsumerState<SelfDashboardPage> {
  late final OutboundIpProbe _probe;

  @override
  void initState() {
    super.initState();
    _probe = ref.read(outboundIpProbeProvider.notifier)..watch(routedOutbound);
  }

  @override
  void dispose() {
    _probe.unwatch(routedOutbound);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final running = ref.watch(isStartProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
      children: [
        _StatusCard(running: running, probe: _probe),
        const SizedBox(height: 16),
        const _SpeedCard(),
        const SizedBox(height: 16),
        const _ModeCard(),
        const SizedBox(height: 16),
        _ProfileCard(onOpenProfiles: widget.onOpenProfiles),
      ],
    );
  }
}

class _StatusCard extends ConsumerWidget {
  const _StatusCard({required this.running, required this.probe});

  final bool running;
  final OutboundIpProbe probe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final entry = ref.watch(
      outboundIpProbeProvider.select((state) => state.entryOf(routedOutbound)),
    );
    final ipInfo = entry.value;
    final quality = ipInfo == null
        ? null
        : ref.watch(ipQualityProvider(ipInfo.ip)).value;
    final organization = switch (quality) {
      IpQuality(organization: final name?) when name.isNotEmpty => name,
      IpQuality(asn: final asn?) => 'AS$asn',
      _ => null,
    };
    return SelfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlyphIcon(AppGlyphs.exchanges, size: 20, color: palette.subText),
              const SizedBox(width: 8),
              Text('状态', style: selfStyle(context, AppTextStyle.headline)),
              const SizedBox(width: 10),
              SelfChip(
                label: running ? '运行中' : '未运行',
                color: running ? const Color(0xFF34C759) : null,
              ),
              const Spacer(),
              SelfTap(
                radius: 999,
                onTap: () => probe.refresh(const [routedOutbound]),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: GlyphIcon(
                    AppGlyphs.refresh,
                    size: 18,
                    color: palette.subText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ipInfo == null
                          ? '—'
                          : '${flagEmoji(ipInfo.countryCode)} ${ipInfo.ip}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: selfStyle(
                        context,
                        AppTextStyle.title2,
                        emphasized: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SelfChip(label: running ? '代理出口' : '本地网络'),
                        if (ipInfo != null && ipInfo.countryCode.isNotEmpty)
                          SelfChip(label: ipInfo.countryCode.toUpperCase()),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        // 运行时长每秒变化，单独订阅，避免整张玻璃卡片每秒重建。
                        Consumer(
                          builder: (context, ref, _) => _Metric(
                            label: '运行时长',
                            value: running
                                ? getTimeText(ref.watch(runTimeProvider))
                                : '—',
                          ),
                        ),
                        const SizedBox(width: 28),
                        Expanded(
                          child: _Metric(
                            label: '组织',
                            value: organization ?? '—',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              _PowerButton(running: running),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: selfStyle(
            context,
            AppTextStyle.footnote,
            color: palette.subText,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: selfStyle(context, AppTextStyle.subheadline, emphasized: true),
        ),
      ],
    );
  }
}

class _PowerButton extends ConsumerWidget {
  const _PowerButton({required this.running});

  final bool running;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final color = running ? palette.accent : palette.innerSolid;
    return GestureDetector(
      onTap: () => ref.read(commonActionProvider.notifier).toggleRunning(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        width: 104,
        height: 104,
        decoration: ShapeDecoration(
          color: color,
          shape: const CircleBorder(),
          shadows: running
              ? [
                  BoxShadow(
                    color: palette.accent.withValues(alpha: 0.45),
                    blurRadius: 28,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Center(
          child: GlyphIcon(
            AppGlyphs.power,
            size: 44,
            color: running ? palette.onAccent : palette.subText,
          ),
        ),
      ),
    );
  }
}

class _SpeedCard extends ConsumerWidget {
  const _SpeedCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final traffic = ref.watch(
      trafficsProvider.select(
        (state) => state.list.isEmpty ? const Traffic() : state.list.last,
      ),
    );
    final total = ref.watch(totalTrafficProvider);
    return SelfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SelfSectionTitle(icon: AppGlyphs.clock, title: '网络速度'),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _SpeedCell(
                  label: '↑ 上传',
                  speed: traffic.up,
                  total: total.up,
                  color: palette.text,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SpeedCell(
                  label: '↓ 下载',
                  speed: traffic.down,
                  total: total.down,
                  color: palette.accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpeedCell extends StatelessWidget {
  const _SpeedCell({
    required this.label,
    required this.speed,
    required this.total,
    required this.color,
  });

  final String label;
  final num speed;
  final num total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: palette.innerSolid.withValues(alpha: 0.72),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: selfStyle(
              context,
              AppTextStyle.footnote,
              color: palette.subText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${formatBytes(speed)}/s',
            maxLines: 1,
            style: selfStyle(
              context,
              AppTextStyle.title1,
              color: color,
              emphasized: true,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '累计 ${formatBytes(total)}',
            style: selfStyle(
              context,
              AppTextStyle.footnote,
              color: palette.faintText,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends ConsumerWidget {
  const _ModeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    const modes = [
      (Mode.rule, '规则', AppGlyphs.profiles),
      (Mode.global, '全局', AppGlyphs.proxies),
      (Mode.direct, '直连', AppGlyphs.target),
    ];
    return SelfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SelfSectionTitle(icon: AppGlyphs.exchanges, title: '出站'),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (value, label, icon) in modes) ...[
                Expanded(
                  child: SelfTap(
                    radius: 999,
                    color: mode == value ? palette.accent : palette.innerSolid,
                    onTap: () => ref
                        .read(patchClashConfigProvider.notifier)
                        .update((state) => state.copyWith(mode: value)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Column(
                        children: [
                          GlyphIcon(
                            icon,
                            size: 22,
                            color: mode == value
                                ? palette.onAccent
                                : palette.subText,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            style: selfStyle(
                              context,
                              AppTextStyle.subheadline,
                              color: mode == value
                                  ? palette.onAccent
                                  : palette.subText,
                              emphasized: mode == value,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (value != Mode.direct) const SizedBox(width: 10),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.onOpenProfiles});

  final VoidCallback onOpenProfiles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final profile = ref.watch(currentProfileProvider);
    final info = profile?.subscriptionInfo;
    final usage = info?.usage;
    final expire = info?.expireDate;
    final remainDays = expire?.difference(DateTime.now()).inDays;
    return SelfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelfSectionTitle(
            icon: AppGlyphs.profiles,
            title: '配置',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (profile != null)
                  SelfTap(
                    radius: 999,
                    onTap: () => unawaited(
                      ref
                          .read(profilesActionProvider.notifier)
                          .updateProfile(profile),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: GlyphIcon(
                        AppGlyphs.refresh,
                        size: 18,
                        color: palette.subText,
                      ),
                    ),
                  ),
                SelfTap(
                  radius: 999,
                  onTap: onOpenProfiles,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: GlyphIcon(
                      AppGlyphs.chevronForward,
                      size: 18,
                      color: palette.subText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            profile?.realLabel ?? '还没有订阅',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: selfStyle(context, AppTextStyle.title3, emphasized: true),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  profile == null
                      ? '去配置页添加订阅链接'
                      : '更新于 ${_updatedText(profile.lastUpdateDate)}',
                  style: selfStyle(
                    context,
                    AppTextStyle.footnote,
                    color: palette.subText,
                  ),
                ),
              ),
              if (remainDays != null)
                Text(
                  remainDays >= 0 ? '剩余 $remainDays 天' : '已过期',
                  style: selfStyle(
                    context,
                    AppTextStyle.footnote,
                    color: palette.subText,
                  ),
                ),
            ],
          ),
          if (usage != null && info != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  '${(usage * 100).round()}% 已用',
                  style: selfStyle(
                    context,
                    AppTextStyle.subheadline,
                    emphasized: true,
                  ),
                ),
                const Spacer(),
                Text(
                  '${formatBytes(info.upload + info.download)} / '
                  '${formatBytes(info.total)}',
                  style: selfStyle(
                    context,
                    AppTextStyle.footnote,
                    color: palette.subText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _UsageBar(value: usage),
          ],
        ],
      ),
    );
  }

  String _updatedText(DateTime? date) {
    if (date == null) return '未知';
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    return '${diff.inDays} 天前';
  }
}

class _UsageBar extends StatelessWidget {
  const _UsageBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            Container(
              height: 6,
              decoration: ShapeDecoration(
                color: palette.innerSolid,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Container(
              width: constraints.maxWidth * value.clamp(0.0, 1.0),
              height: 6,
              decoration: ShapeDecoration(
                color: palette.accent,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
