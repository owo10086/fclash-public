import 'dart:math';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/controller.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/global_nodes.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/proxies/common.dart';
import 'package:fl_clash/views/proxies/selection_scope.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProxyCard extends StatelessWidget {
  final String groupName;
  final Proxy proxy;
  final GroupType groupType;
  final ProxyCardType type;
  final String? testUrl;

  const ProxyCard({
    super.key,
    required this.groupName,
    required this.testUrl,
    required this.proxy,
    required this.groupType,
    required this.type,
  });

  Measure get measure => globalState.measure;

  void _handleTestCurrentDelay() {
    proxyDelayTest(proxy, testUrl);
  }

  Widget _buildDelayText() {
    return SizedBox(
      height: measure.labelSmallHeight,
      child: Consumer(
        builder: (context, ref, _) {
          final colors = context.appColors;
          final delay = ref.watch(
            getDelayProvider(proxyName: proxy.name, testUrl: testUrl),
          );
          return FadeThroughBox(
            alignment: !isAndroidUi && type == ProxyCardType.expand
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: delay == 0 || delay == null
                ? SizedBox(
                    height: measure.labelSmallHeight,
                    width: measure.labelSmallHeight,
                    child: delay == 0
                        ? const CircularProgressIndicator(strokeWidth: 2)
                        : IconButton(
                            icon: Icon(Icons.bolt, color: colors.accent),
                            iconSize: globalState.measure.labelSmallHeight,
                            padding: EdgeInsets.zero,
                            onPressed: _handleTestCurrentDelay,
                          ),
                  )
                : GestureDetector(
                    onTap: _handleTestCurrentDelay,
                    child: Text(
                      delay > 0 ? '$delay ms' : '超时',
                      style: context.textTheme.labelSmall?.copyWith(
                        overflow: TextOverflow.ellipsis,
                        color: utils.getDelayColor(delay),
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }

  Widget _buildProxyNameText(BuildContext context) {
    final colors = context.appColors;
    if (type == ProxyCardType.min) {
      return SizedBox(
        height: getProxyCardNameHeight(),
        child: EmojiText(
          proxy.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: getProxyCardNameStyle(
            context,
          )?.copyWith(color: colors.primaryText),
        ),
      );
    } else {
      return SizedBox(
        height: measure.bodyMediumHeight * 2,
        child: EmojiText(
          proxy.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.bodyMedium?.copyWith(
            color: colors.primaryText,
          ),
        ),
      );
    }
  }

  Widget _buildProxyTypeText(BuildContext context) {
    final colors = context.appColors;
    return TooltipText(
      text: Text(
        proxy.type,
        style: context.textTheme.bodySmall?.copyWith(
          overflow: TextOverflow.ellipsis,
          color: colors.secondaryText,
        ),
      ),
    );
  }

  Widget _buildCompactContent(BuildContext context, Widget delayText) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: proxyCardMinVerticalPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildProxyNameText(context),
          const SizedBox(height: proxyCardCompactContentSpacing),
          SizedBox(
            height: getProxyCardCompactInfoHeight(),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(flex: 1, child: _buildProxyTypeText(context)),
                delayText,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAndroidContent(BuildContext context, Widget delayText) {
    final showType =
        GroupType.values.any((type) => type.name == proxy.type) ||
        [
          'Direct',
          'Reject',
          'RejectDrop',
          'Pass',
          'Compatible',
        ].contains(proxy.type);
    final nameStyle = getProxyCardNameStyle(
      context,
    )?.copyWith(color: context.appColors.primaryText);
    final secondStyle = context.textTheme.bodySmall?.copyWith(
      color: context.appColors.primaryText,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: proxyCardMinVerticalPadding,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final markWidth = groupType.isComputedSelected ? 24.0 : 0.0;
          final painter = TextPainter(
            text: EmojiText(proxy.name, style: nameStyle).textSpan,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: max(0, constraints.maxWidth - markWidth));
          final end = showType
              ? proxy.name.length
              : painter.getLineBoundary(const TextPosition(offset: 0)).end;
          painter.dispose();
          // 测量与实际渲染使用相同的 Emoji 字体，避免切开国旗或倍率说明。
          final first = proxy.name.substring(0, end).trimRight();
          final rest = proxy.name.substring(end).trimLeft();
          final delayPainter = TextPainter(
            text: TextSpan(
              text: '${httpTimeoutDuration.inMilliseconds} ms',
              style: context.textTheme.labelSmall,
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final numericWidth = delayPainter.width;
          delayPainter.text = TextSpan(
            text: '超时',
            style: context.textTheme.labelSmall,
          );
          delayPainter.layout();
          final delayWidth =
              (max(numericWidth, delayPainter.width).ceilToDouble() + 2).clamp(
                0.0,
                (constraints.maxWidth - 4).clamp(0.0, double.infinity),
              );
          delayPainter.dispose();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: getProxyCardNameHeight(),
                child: Padding(
                  padding: EdgeInsets.only(right: markWidth),
                  child: EmojiText(
                    first,
                    style: nameStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(height: proxyCardCompactContentSpacing),
              SizedBox(
                height: getProxyCardCompactInfoHeight(),
                child: Row(
                  children: [
                    Expanded(
                      child: showType
                          ? _buildProxyTypeText(context)
                          : EmojiText(
                              rest,
                              style: secondStyle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: delayWidth,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: delayText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _changeProxy(BuildContext context, WidgetRef ref) async {
    final isComputedSelected = groupType.isComputedSelected;
    final isSelector = groupType == GroupType.Selector;
    if (isComputedSelected || isSelector) {
      final scope = ProxySelectionScope.of(context);
      final currentProxyName = ref.read(getProxyNameProvider(groupName));
      final nextProxyName = switch (isComputedSelected) {
        true =>
          scope?.canSelect == null && currentProxyName == proxy.name
              ? ''
              : proxy.name,
        false => proxy.name,
      };
      if (scope?.canSelect?.call(groupName, nextProxyName) == false) return;
      if (scope != null) {
        await scope.onSelect(groupName, nextProxyName);
      } else {
        await appController.changeProxyDebounce(groupName, nextProxyName);
      }
      return;
    }
    globalState.showNotifier(appLocalizations.notSelectedTip);
  }

  @override
  Widget build(BuildContext context) {
    final measure = globalState.measure;
    final delayText = _buildDelayText();
    final proxyNameText = _buildProxyNameText(context);
    final child = isAndroidUi
        ? _buildAndroidContent(context, delayText)
        : type == ProxyCardType.min
        ? _buildCompactContent(context, delayText)
        : Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.cardPadding,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                proxyNameText,
                const SizedBox(height: AppSpacing.component),
                if (type == ProxyCardType.expand) ...[
                  SizedBox(
                    height: measure.bodySmallHeight,
                    child: _ProxyDesc(proxy: proxy),
                  ),
                  const SizedBox(height: 6),
                  delayText,
                ] else
                  SizedBox(
                    height: measure.bodySmallHeight,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(flex: 1, child: _buildProxyTypeText(context)),
                        delayText,
                      ],
                    ),
                  ),
              ],
            ),
          );
    return Stack(
      children: [
        Consumer(
          builder: (_, ref, child) {
            var selectedProxyName = ref.watch(
              getSelectedProxyNameProvider(groupName),
            );
            if (groupName == 'GLOBAL' &&
                ref.watch(patchClashConfigProvider).mode == Mode.global) {
              final global = ref.watch(globalNodeStateProvider);
              selectedProxyName = global.pending ?? global.confirmed;
            }
            final scope = ProxySelectionScope.of(context);
            final nextName =
                scope?.canSelect == null &&
                    groupType.isComputedSelected &&
                    selectedProxyName == proxy.name
                ? ''
                : proxy.name;
            final allowed = scope?.canSelect?.call(groupName, nextName) ?? true;
            return Semantics(
              enabled: allowed,
              hint: allowed ? null : '请先完成延迟测试，再选择有延迟的节点',
              child: CommonCard(
                key: key,
                onPressed: allowed
                    ? () {
                        _changeProxy(context, ref);
                      }
                    : null,
                radius: AppRadius.input,
                isSelected: selectedProxyName == proxy.name,
                selectedBorderSide: BorderSide(
                  color: context.appColors.accent,
                  width: 1.5,
                ),
                child: child!,
              ),
            );
          },
          child: child,
        ),
        if (groupType.isComputedSelected)
          Positioned(
            top: 0,
            right: 0,
            child: _ProxyComputedMark(groupName: groupName, proxy: proxy),
          ),
      ],
    );
  }
}

class _ProxyDesc extends ConsumerWidget {
  final Proxy proxy;

  const _ProxyDesc({required this.proxy});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final desc = ref.watch(getProxyDescProvider(proxy));
    return EmojiText(
      desc,
      overflow: TextOverflow.ellipsis,
      style: context.textTheme.bodySmall?.copyWith(color: colors.secondaryText),
    );
  }
}

class _ProxyComputedMark extends ConsumerWidget {
  final String groupName;
  final Proxy proxy;

  const _ProxyComputedMark({required this.groupName, required this.proxy});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proxyName = ref.watch(getProxyNameProvider(groupName));
    if (proxyName != proxy.name) {
      return SizedBox();
    }
    return Container(
      alignment: Alignment.topRight,
      margin: const EdgeInsets.all(8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.secondaryContainer,
        ),
        child: const SelectIcon(),
      ),
    );
  }
}
