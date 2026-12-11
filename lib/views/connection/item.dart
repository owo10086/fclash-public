import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/services/remote_config/remote_config_service.dart';
import 'package:fl_clash/widgets/package_icon.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 收集当前品牌与配置分组名，用于连接链路中隐藏顶层品牌分组。
final connectionHiddenBrandNamesProvider = Provider<Set<String>>((ref) {
  final names = <String>{
    appName.trim(),
    RemoteConfigService.configuredAppName.trim(),
  };
  if (ref.exists(remoteConfigProvider)) {
    final remoteName = ref
        .watch(remoteConfigProvider)
        .value
        ?.branding
        .name
        .trim();
    if (remoteName != null) {
      names.add(remoteName);
    }
  }
  final bundledName = ref
      .watch(bundledRemoteConfigProvider)
      .value
      ?.branding
      .name
      .trim();
  if (bundledName != null) {
    names.add(bundledName);
  }
  final profileLabel = ref.watch(
    currentProfileProvider.select((profile) => profile?.label.trim()),
  );
  if (profileLabel != null) {
    names.add(profileLabel);
  }
  names.remove('');
  return names;
});

class TrackerInfoItem extends ConsumerWidget {
  final TrackerInfo trackerInfo;
  final Function(String)? onClickKeyword;
  final Widget? trailing;
  final String detailTitle;

  const TrackerInfoItem({
    super.key,
    required this.trackerInfo,
    this.onClickKeyword,
    this.trailing,
    required this.detailTitle,
  });

  String _getMetaText(TrackerInfo trackerInfo) {
    final progress = trackerInfo.progressText;
    if (progress.isEmpty) {
      return trackerInfo.start.lastUpdateTimeDesc;
    }
    return '${trackerInfo.start.lastUpdateTimeDesc} · $progress';
  }

  String _getTrafficText(TrackerInfo trackerInfo) {
    return Traffic(up: trackerInfo.upload, down: trackerInfo.download).desc;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showPackageIcon = ref.watch(
      patchClashConfigProvider.select(
        (state) =>
            state.findProcessMode == FindProcessMode.always && system.isAndroid,
      ),
    );
    final hiddenBrands = ref.watch(connectionHiddenBrandNamesProvider);
    final displayChains = trackerInfo.visibleChains(hiddenBrands);
    final networkLabel = trackerInfo.metadata.network.trim().toUpperCase();
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;

    final icon = showPackageIcon
        ? GestureDetector(
            onTap: () {
              if (onClickKeyword == null) return;
              final process = trackerInfo.metadata.process;
              if (process.isEmpty) return;
              onClickKeyword!(process);
            },
            child: SizedBox(
              width: 28,
              height: 28,
              child: PackageIcon(packageName: trackerInfo.metadata.process),
            ),
          )
        : null;

    final firstLine = Row(
      spacing: 8,
      children: [
        Expanded(
          child: Row(
            spacing: 6,
            children: [
              Flexible(
                child: Text(
                  trackerInfo.desc,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                  ),
                ),
              ),
              if (networkLabel.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    networkLabel,
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      height: 1.1,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Text(
          _getTrafficText(trackerInfo),
          maxLines: 1,
          style: textTheme.bodySmall?.copyWith(
            fontSize: 11.5,
            height: 1.2,
            color: colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );

    final secondLine = LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                _getMetaText(trackerInfo),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  height: 1.2,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            if (displayChains.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.62,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      for (final chain in displayChains)
                        CommonChip(
                          compact: true,
                          label: chain,
                          labelStyle: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () {
                            if (onClickKeyword == null) return;
                            onClickKeyword!(chain);
                          },
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );

    return InkWell(
      onTap: () {
        showExtend(
          context,
          builder: (_, type) {
            return AdaptiveSheetScaffold(
              type: type,
              body: TrackerInfoDetailView(trackerInfo: trackerInfo),
              title: detailTitle,
            );
          },
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          spacing: 10,
          children: [
            if (icon != null) icon,
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  firstLine,
                  const SizedBox(height: 3),
                  secondLine,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TrackerInfoDetailView extends ConsumerWidget {
  final TrackerInfo trackerInfo;

  const TrackerInfoDetailView({super.key, required this.trackerInfo});

  String _getRuleText() {
    final rule = trackerInfo.rule;
    final rulePayload = trackerInfo.rulePayload;
    if (rulePayload.isNotEmpty) {
      return '$rule($rulePayload)';
    }
    return rule;
  }

  String _getProcessText() {
    final process = trackerInfo.metadata.process;
    final uid = trackerInfo.metadata.uid;
    if (uid != 0) {
      return '$process($uid)';
    }
    return process;
  }

  String _getHostText() {
    final host = trackerInfo.metadata.host.trim();
    if (host.isEmpty) {
      return '';
    }
    return formatTrackerEndpoint(host, trackerInfo.metadata.destinationPort);
  }

  String _getDestinationText() {
    final destinationIP = trackerInfo.metadata.destinationIP.trim();
    if (destinationIP.isEmpty) {
      return '';
    }
    return formatTrackerEndpoint(
      destinationIP,
      trackerInfo.metadata.destinationPort,
    );
  }

  Widget _buildChains(Set<String> hiddenBrands) {
    final chainText = trackerInfo.visibleChainsText(hiddenBrands);
    return _buildItem(
      title: appLocalizations.proxyChains,
      desc: chainText.isEmpty ? '—' : chainText,
    );
  }

  Widget _buildItem({
    required String title,
    required String desc,
    bool quickCopy = false,
  }) {
    return ListItem(
      dense: true,
      minTileHeight: 40,
      minVerticalPadding: 4,
      title: Row(
        spacing: 16,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 4,
            children: [
              Text(title),
              if (quickCopy)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.content_copy, size: 18),
                    onPressed: () {},
                  ),
                ),
            ],
          ),
          Flexible(child: Text(desc, textAlign: TextAlign.end)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hiddenBrands = ref.watch(connectionHiddenBrandNamesProvider);
    final hostText = _getHostText();
    final destinationText = _getDestinationText();
    final networkText = trackerInfo.metadata.network.trim().toUpperCase();
    final items = [
      _buildItem(
        title: appLocalizations.creationTime,
        desc: trackerInfo.start.toLocal().showFull,
      ),
      if (_getProcessText().isNotEmpty)
        _buildItem(title: appLocalizations.process, desc: _getProcessText()),
      if (networkText.isNotEmpty)
        _buildItem(title: appLocalizations.networkType, desc: networkText),
      _buildItem(title: appLocalizations.rule, desc: _getRuleText()),
      if (hostText.isNotEmpty)
        _buildItem(title: appLocalizations.host, desc: hostText)
      else if (destinationText.isNotEmpty)
        _buildItem(title: appLocalizations.destination, desc: destinationText),
      _buildItem(
        title: appLocalizations.upload,
        desc: trackerInfo.upload.traffic.show,
      ),
      _buildItem(
        title: appLocalizations.download,
        desc: trackerInfo.download.traffic.show,
      ),
      _buildChains(hiddenBrands),
    ];
    return SelectionArea(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: items.length,
        itemBuilder: (_, index) {
          return items[index];
        },
      ),
    );
  }
}
