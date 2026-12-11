import 'dart:math';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/delay_batch_result.dart';
import 'package:fl_clash/onboarding/first_use_overlay.dart';
import 'package:fl_clash/common/proxy_search.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/common.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';
import 'common.dart';

typedef ProxyGroupViewKeyMap = Map<String, GlobalKey<ProxyGroupViewState>>;

class ProxiesTabView extends ConsumerStatefulWidget {
  const ProxiesTabView({super.key, this.guided = false});

  final bool guided;

  static Map<String, PageStorageKey> pageListStoreMap = {};

  @override
  ConsumerState<ProxiesTabView> createState() => ProxiesTabViewState();
}

class ProxiesTabViewState extends ConsumerState<ProxiesTabView>
    with TickerProviderStateMixin {
  TabController? _tabController;
  final _hasMoreButtonNotifier = ValueNotifier<bool>(false);
  final ProxyGroupViewKeyMap _keyMap = {};

  @override
  void initState() {
    super.initState();
    ref.listenManual(proxiesTabControllerStateProvider, (prev, next) {
      if (prev == next) {
        return;
      }
      if (!stringListEquality.equals(prev?.a, next.a)) {
        _destroyTabController();
        final groupNames = next.a;
        final currentGroupName = next.b;
        final index = groupNames.indexWhere((item) => item == currentGroupName);
        _updateTabController(groupNames.length, index);
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _destroyTabController();
    _hasMoreButtonNotifier.dispose();
    super.dispose();
  }

  void scrollToGroupSelected() {
    final currentGroupName = ref.read(proxiesTabStateProvider).currentGroupName;
    _keyMap[currentGroupName]?.currentState?.scrollToSelected();
  }

  Future<DelayBatchResult> delayTestCurrentGroup() async {
    final currentGroupName = ref.read(proxiesTabStateProvider).currentGroupName;
    final currentState = _keyMap[currentGroupName]?.currentState;
    return delayTest(currentState?.searchProxies ?? [], currentState?.testUrl);
  }

  Widget _buildMoreButton() {
    return Consumer(
      builder: (_, ref, _) {
        final isMobileView = ref.watch(isMobileViewProvider);
        return IconButton(
          padding: const EdgeInsets.all(10),
          iconSize: 22,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          onPressed: _showMoreMenu,
          icon: isMobileView
              ? const Icon(Icons.expand_more)
              : const Icon(Icons.chevron_right),
        );
      },
    );
  }

  void _showMoreMenu() {
    showSheet(
      context: context,
      props: SheetProps(isScrollControlled: false),
      builder: (_, type) {
        return AdaptiveSheetScaffold(
          type: type,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Consumer(
              builder: (_, ref, _) {
                final state = ref.watch(proxiesTabControllerStateProvider);
                final groupNames = state.a;
                final currentGroupName = state.b;
                return SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    runSpacing: 8,
                    spacing: 8,
                    children: [
                      for (final groupName in groupNames)
                        SettingTextCard(
                          groupName,
                          onPressed: () {
                            final index = groupNames.indexWhere(
                              (item) => item == groupName,
                            );
                            if (!mounted ||
                                index < 0 ||
                                index >= (_tabController?.length ?? 0)) {
                              return;
                            }
                            _tabController?.animateTo(index);
                            _updateCurrentGroupName(groupName);
                            Navigator.of(context).pop();
                          },
                          isSelected: groupName == currentGroupName,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          title: appLocalizations.proxyGroup,
        );
      },
    );
  }

  void _tabControllerListener([int? index]) {
    final controller = _tabController;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(controller, _tabController)) return;
      int? groupIndex = index;
      if (groupIndex == -1) {
        return;
      }
      if (groupIndex == null) {
        final currentIndex = _tabController?.index;
        groupIndex = currentIndex;
      }
      final currentGroups = ref.read(proxiesTabStateProvider).groups;
      if (groupIndex == null ||
          groupIndex < 0 ||
          groupIndex >= currentGroups.length) {
        return;
      }
      final currentGroup = currentGroups[groupIndex];
      _updateCurrentGroupName(currentGroup.name);
    });
  }

  void _updateCurrentGroupName(String groupName) {
    final profile = ref.read(currentProfileProvider);
    if (profile == null || profile.currentGroupName == groupName) return;
    ref
        .read(profilesProvider.notifier)
        .put(profile.copyWith(currentGroupName: groupName));
  }

  void _destroyTabController() {
    _tabController?.removeListener(_tabControllerListener);
    _tabController?.dispose();
    _tabController = null;
  }

  void _updateTabController(int length, int index) {
    _destroyTabController();
    if (!mounted || length == 0) {
      return;
    }
    final realIndex = index == -1 ? 0 : index;
    _tabController ??= TabController(
      length: length,
      initialIndex: realIndex,
      vsync: this,
    );
    _tabControllerListener(realIndex);
    _tabController?.addListener(_tabControllerListener);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeSettingProvider.select((state) => state.textScale));
    final state = ref.watch(proxiesTabStateProvider.select((state) => state));
    final groups = state.groups;
    if (groups.isEmpty || _tabController == null) {
      return NullStatus(
        illustration: ProxyEmptyIllustration(),
        label: appLocalizations.nullTip(appLocalizations.proxies),
      );
    }
    _keyMap.removeWhere(
      (name, _) => !groups.any((group) => group.name == name),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (scrollNotification) {
            _hasMoreButtonNotifier.value =
                scrollNotification.metrics.maxScrollExtent > 0;
            return false;
          },
          child: ValueListenableBuilder(
            valueListenable: _hasMoreButtonNotifier,
            builder: (_, value, child) {
              return Stack(
                alignment: AlignmentDirectional.centerStart,
                children: [
                  FirstUseTarget(
                    id: FirstUseTargetId.groupSelector,
                    child: TabBar(
                      controller: _tabController,
                      padding: EdgeInsets.only(
                        left: 16,
                        right: 16 + (value ? 16 : 0),
                      ),
                      dividerColor: Colors.transparent,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      overlayColor: const WidgetStatePropertyAll(
                        Colors.transparent,
                      ),
                      tabs: [
                        for (final group in groups)
                          Tab(
                            child: Builder(
                              builder: (context) {
                                return EmojiText(
                                  group.name,
                                  style: DefaultTextStyle.of(context).style,
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (value) Positioned(right: 0, child: child!),
                ],
              );
            },
            child: Container(
              key: const ValueKey<String>('proxies-tab-more-mask'),
              width: 56,
              alignment: Alignment.centerRight,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    context.appColors.canvas.withValues(alpha: 0),
                    context.appColors.canvas,
                  ],
                  stops: const [0.0, 0.35],
                ),
              ),
              child: _buildMoreButton(),
            ),
          ),
        ),
        Expanded(
          child: _guidedGrid(
            TabBarView(
              controller: _tabController,
              children: [
                for (final group in groups)
                  ProxyGroupView(
                    key: _keyMap.updateCacheValue(
                      group.name,
                      () => GlobalKey<ProxyGroupViewState>(),
                    ),
                    group: group,
                    columns: state.columns,
                    cardType: state.proxyCardType,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _guidedGrid(Widget child) =>
      widget.guided ? FirstUseNodeViewport(child: child) : child;
}

class ProxyGroupView extends ConsumerStatefulWidget {
  final Group group;
  final int columns;
  final ProxyCardType cardType;

  const ProxyGroupView({
    super.key,
    required this.group,
    required this.columns,
    required this.cardType,
  });

  @override
  ConsumerState<ProxyGroupView> createState() => ProxyGroupViewState();
}

class ProxyGroupViewState extends ConsumerState<ProxyGroupView> {
  late final ScrollController _controller;
  int _columns = 2;

  List<Proxy> currentProxies = [];
  String? testUrl;

  List<Proxy> get searchProxies {
    final query = ref.read(queryProvider(QueryTag.proxies));
    return proxySearchTargets(
      ref.read(currentGroupsStateProvider).value,
      widget.group.name,
      query,
    );
  }

  @override
  void initState() {
    super.initState();
    _controller = ScrollController();
  }

  PageStorageKey _getPageStorageKey() {
    final profile = ref.read(currentProfileProvider);
    final key =
        '${profile?.id}_${ScrollPositionCacheKey.proxiesTabList.name}_${widget.group.name}';
    return ProxiesTabView.pageListStoreMap.updateCacheValue(
      key,
      () => PageStorageKey(key),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void scrollToSelected() {
    if (!mounted ||
        !_controller.hasClients ||
        _controller.position.maxScrollExtent == 0) {
      return;
    }
    _controller.animateTo(
      min(
        16 +
            getScrollToSelectedOffset(
              groupName: widget.group.name,
              proxies: currentProxies,
              columns: _columns,
            ),
        _controller.position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeIn,
    );
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final proxies = group.all;
    testUrl = group.testUrl;
    currentProxies = proxies;
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = ref.watch(
          proxiesStyleSettingProvider.select((props) => props.layout),
        );
        _columns = utils.getProxiesColumns(constraints.maxWidth, layout);
        return CommonScrollBar(
          controller: _controller,
          child: GridView.builder(
            key: _getPageStorageKey(),
            controller: _controller,
            padding: const EdgeInsets.only(
              top: AppSpacing.pageHorizontal,
              left: AppSpacing.pageHorizontal,
              right: AppSpacing.pageHorizontal,
              bottom: 96,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _columns,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: getItemHeight(widget.cardType),
            ),
            itemCount: currentProxies.length,
            itemBuilder: (_, index) {
              final proxy = currentProxies[index];
              return ProxyCard(
                testUrl: group.testUrl,
                groupType: group.type,
                type: widget.cardType,
                proxy: proxy,
                groupName: group.name,
              );
            },
          ),
        );
      },
    );
  }
}

class DelayTestButton extends StatefulWidget {
  final Future<void> Function() onClick;
  final bool compact;

  const DelayTestButton({
    super.key,
    required this.onClick,
    this.compact = false,
  });

  @override
  State<DelayTestButton> createState() => _DelayTestButtonState();
}

class _DelayTestButtonState extends State<DelayTestButton> {
  bool _isTesting = false;

  Future<void> _healthcheck() async {
    if (_isTesting) return;
    setState(() => _isTesting = true);
    try {
      await widget.onClick();
    } finally {
      if (mounted) setState(() => _isTesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final icon = _isTesting
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 1.5),
          )
        : Icon(isAndroidUi ? Icons.bolt : Icons.network_ping, size: 18);
    if (widget.compact) {
      return IconButton(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        tooltip: appLocalizations.delayTest,
        onPressed: _isTesting ? null : _healthcheck,
        icon: icon,
      );
    }
    return Tooltip(
      message: appLocalizations.delayTest,
      child: TextButton.icon(
        onPressed: _isTesting ? null : _healthcheck,
        icon: icon,
        label: Text(
          appLocalizations.delayTest,
          style: AppTextStyles.caption1Style,
        ),
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: EdgeInsets.symmetric(
            horizontal: isAndroidUi ? 8 : 12,
            vertical: 8,
          ),
          foregroundColor: context.appColors.primaryText,
        ),
      ),
    );
  }
}
