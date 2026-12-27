import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'self_theme.dart';

class SelfProfilesPage extends ConsumerStatefulWidget {
  const SelfProfilesPage({super.key});

  @override
  ConsumerState<SelfProfilesPage> createState() => _SelfProfilesPageState();
}

class _SelfProfilesPageState extends ConsumerState<SelfProfilesPage> {
  final _linkController = TextEditingController();

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  void _add() {
    final link = _linkController.text.trim();
    if (link.isEmpty) return;
    _linkController.clear();
    unawaited(
      ref.read(profilesActionProvider.notifier).addProfileFromLink(link),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    final profiles = ref.watch(profilesProvider);
    final currentId = ref.watch(currentProfileIdProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
      children: [
        SelfCard(
          solid: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SelfSectionTitle(icon: AppGlyphs.add, title: '添加订阅'),
              const SizedBox(height: 14),
              GlassTextField(
                controller: _linkController,
                placeholder: '粘贴 Clash 订阅链接',
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: true,
                onSubmitted: (_) => _add(),
              ),
              const SizedBox(height: 12),
              SelfTap(
                radius: 999,
                color: palette.accent,
                onTap: _add,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Center(
                    child: Text(
                      '下载订阅',
                      style: selfStyle(
                        context,
                        AppTextStyle.headline,
                        color: palette.onAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (profiles.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 60),
            child: Center(
              child: Text(
                '还没有订阅',
                style: selfStyle(
                  context,
                  AppTextStyle.body,
                  color: palette.subText,
                ),
              ),
            ),
          )
        else
          for (final profile in profiles) ...[
            _ProfileCard(profile: profile, isCurrent: profile.id == currentId),
            const SizedBox(height: 14),
          ],
      ],
    );
  }
}

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.profile, required this.isCurrent});

  final Profile profile;
  final bool isCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SelfTheme.of(context);
    final info = profile.subscriptionInfo;
    final usage = info?.usage;
    return SelfCard(
      solid: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  profile.realLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: selfStyle(
                    context,
                    AppTextStyle.headline,
                    color: isCurrent ? palette.accent : palette.text,
                  ),
                ),
              ),
              if (isCurrent) SelfChip(label: '使用中', color: palette.accent),
            ],
          ),
          if (profile.url.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              Uri.tryParse(profile.url)?.host ?? profile.url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: selfStyle(
                context,
                AppTextStyle.footnote,
                color: palette.faintText,
              ),
            ),
          ],
          if (usage != null && info != null) ...[
            const SizedBox(height: 12),
            Text(
              '已用 ${(usage * 100).round()}% · '
              '${formatBytes(info.upload + info.download)} / '
              '${formatBytes(info.total)}',
              style: selfStyle(
                context,
                AppTextStyle.footnote,
                color: palette.subText,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  '自动更新',
                  style: selfStyle(context, AppTextStyle.body),
                ),
              ),
              GlassSwitch(
                value: profile.autoUpdate,
                activeColor: palette.accent,
                onChanged: (value) => unawaited(
                  ref
                      .read(profilesActionProvider.notifier)
                      .saveProfile(profile.copyWith(autoUpdate: value)),
                ),
              ),
            ],
          ),
          if (profile.autoUpdate) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final hours in const [1, 3, 6, 12, 24, 48])
                  SelfTap(
                    radius: 999,
                    color: profile.autoUpdateDuration.inHours == hours
                        ? palette.accent
                        : palette.innerSolid,
                    onTap: () => unawaited(
                      ref
                          .read(profilesActionProvider.notifier)
                          .saveProfile(
                            profile.copyWith(
                              autoUpdateDuration: Duration(hours: hours),
                            ),
                          ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Text(
                        '$hours 小时',
                        style: selfStyle(
                          context,
                          AppTextStyle.footnote,
                          color: profile.autoUpdateDuration.inHours == hours
                              ? palette.onAccent
                              : palette.subText,
                          emphasized:
                              profile.autoUpdateDuration.inHours == hours,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              if (!isCurrent)
                _ActionButton(
                  label: '使用',
                  primary: true,
                  onTap: () => ref
                      .read(profilesActionProvider.notifier)
                      .putProfile(profile),
                ),
              if (!isCurrent) const SizedBox(width: 10),
              _ActionButton(
                label: '更新',
                onTap: () => unawaited(
                  ref
                      .read(profilesActionProvider.notifier)
                      .updateProfile(profile),
                ),
              ),
              const SizedBox(width: 10),
              _ActionButton(
                label: '删除',
                danger: true,
                onTap: () => unawaited(_confirmDelete(context, ref)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await dialogs.showMessage(
      context: context,
      title: '删除订阅',
      message: TextSpan(text: '确定删除「${profile.realLabel}」吗？'),
      confirmText: '删除',
      cancelText: '取消',
      destructive: true,
    );
    if (confirmed == true) {
      await ref.read(profilesActionProvider.notifier).deleteProfile(profile.id);
    }
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.onTap,
    this.primary = false,
    this.danger = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final palette = SelfTheme.of(context);
    return SelfTap(
      radius: 999,
      color: primary ? palette.accent : palette.innerSolid,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        child: Text(
          label,
          style: selfStyle(
            context,
            AppTextStyle.subheadline,
            color: primary
                ? palette.onAccent
                : danger
                ? const Color(0xFFFF453A)
                : palette.text,
            emphasized: true,
          ),
        ),
      ),
    );
  }
}
