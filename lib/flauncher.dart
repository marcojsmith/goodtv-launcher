/*
 * FLauncher
 * Copyright (C) 2021  Étienne Fesser
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:goodtv_launcher/actions.dart';
import 'package:goodtv_launcher/custom_traversal_policy.dart';
import 'package:goodtv_launcher/flauncher_channel.dart';
import 'package:goodtv_launcher/providers/apps_service.dart';
import 'package:goodtv_launcher/providers/launcher_state.dart';
import 'package:goodtv_launcher/providers/settings_service.dart';
import 'package:goodtv_launcher/providers/wallpaper_service.dart';
import 'package:goodtv_launcher/providers/watch_next_service.dart';
import 'package:goodtv_launcher/widgets/app_card.dart';
import 'package:goodtv_launcher/widgets/app_spotlight.dart';
import 'package:goodtv_launcher/widgets/cached_blur_backdrop.dart';
import 'package:goodtv_launcher/widgets/category_row.dart';
import 'package:goodtv_launcher/widgets/dock_shelf.dart';
import 'package:goodtv_launcher/widgets/launcher_alternative_view.dart';
import 'package:goodtv_launcher/widgets/focus_aware_app_bar.dart';
import 'package:goodtv_launcher/widgets/home_hero.dart';
import 'package:goodtv_launcher/widgets/settings/applications_panel_page.dart';
import 'package:goodtv_launcher/widgets/settings/settings_panel.dart';
import 'package:goodtv_launcher/widgets/wallpaper_video_background.dart';
import 'package:goodtv_launcher/widgets/wallpaper_transition.dart';
import 'package:goodtv_launcher/widgets/watch_next_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:goodtv_launcher/l10n/app_localizations.dart';

import 'models/app.dart';
import 'models/category.dart';
import 'home_back_shortcut.dart';

const _kDockOuterPadding = EdgeInsets.only(
  left: kLauncherSectionHorizontalPadding,
  right: kLauncherSectionHorizontalPadding,
  top: 10,
  bottom: 16,
);

class FLauncher extends StatefulWidget {
  const FLauncher({super.key});

  @override
  State<FLauncher> createState() => _FLauncherState();
}

class _FLauncherState extends State<FLauncher> with WidgetsBindingObserver {
  final GlobalKey<FocusAwareAppBarState> _appBarKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _watchNextKey = GlobalKey();
  final GlobalKey _dockKey = GlobalKey();
  final ValueNotifier<App?> _focusedDockApp = ValueNotifier<App?>(null);
  final SpotlightStore _spotlights = SpotlightStore();
  int? _selectedCategoryId;
  Timer? _idleTimer;
  bool _idleBackgroundOnly = false;
  bool _wasPaused = false;
  late final HomeBackShortcut _homeBackShortcut;
  late final LauncherState _launcherState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    FLauncherChannel().setHomePressedHandler(_handleHomePressed);
    _launcherState = context.read<LauncherState>();
    _homeBackShortcut = HomeBackShortcut(
      onSingle: () {
        if (mounted &&
            !_wasPaused &&
            (ModalRoute.of(context)?.isCurrent ?? false)) {
          _launcherState.handleBackNavigation(context, bypassShortcut: true);
        }
      },
      onDouble: () {
        if (!mounted || _wasPaused) return;
        _idleTimer?.cancel();
        setState(() => _idleBackgroundOnly = true);
      },
    );
    _launcherState.homeBackHandler = _handleHomeBack;
    _resetIdleTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 100), () {
        if (!mounted) return;
        // Boot focus goes to the first Dock 1 app, not the Settings button.
        _focusFirstAppCardWhenReady();
        if (_scrollController.hasClients) _scrollController.jumpTo(0);
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_spotlights.refresh());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    FLauncherChannel().setHomePressedHandler(null);
    _idleTimer?.cancel();
    _homeBackShortcut.cancel();
    _launcherState.homeBackHandler = null;
    _scrollController.dispose();
    _focusedDockApp.dispose();
    _spotlights.dispose();
    super.dispose();
  }

  void _handleHomePressed() {
    if (!mounted) return;
    _homeBackShortcut.cancel();
    _wakeFromIdle();
    setState(() => _selectedCategoryId = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _revealWatchNextRow();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_spotlights.refresh());
      if (_wasPaused) {
        _wasPaused = false;
        // Keep the existing launcher tree, scroll position and focus alive
        // when returning from an app. Package broadcasts already update the
        // app list, so a full storage reload here only causes a visible Home
        // rebuild. Watch Next can refresh quietly without replacing the UI.
        unawaited(context.read<WatchNextService>().refreshPermissionAndItems());
      }
      _wakeFromIdle();
    } else if (state == AppLifecycleState.paused) {
      _wasPaused = true;
      _homeBackShortcut.cancel();
      _idleTimer?.cancel();
    }
  }

  bool _handleHardwareKey(KeyEvent event) {
    // Releases must not immediately wake a screensaver started by KeyDown.
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    final back =
        event.logicalKey == LogicalKeyboardKey.escape ||
        event.logicalKey == LogicalKeyboardKey.goBack ||
        event.logicalKey == LogicalKeyboardKey.gameButtonB;
    if (back && event is KeyRepeatEvent) return true;
    if (!back) _homeBackShortcut.cancel();
    final wasIdle = _idleBackgroundOnly;
    _wakeFromIdle();
    return wasIdle &&
        event is KeyDownEvent &&
        context.read<SettingsService>().wakeConsumesFirstPress;
  }

  bool _handleHomeBack() {
    if (_wasPaused || !(ModalRoute.of(context)?.isCurrent ?? false))
      return false;
    if (_idleBackgroundOnly) {
      _homeBackShortcut.cancel();
      _wakeFromIdle();
      return true;
    }
    // BACK on any category tab (All Apps, other tabs, Dock 2+) returns Home.
    if (_selectedCategoryId != null) {
      _homeBackShortcut.cancel();
      _returnHome();
      return true;
    }
    if (!context.read<SettingsService>().doubleBackScreensaver) return false;
    _homeBackShortcut.press();
    return true;
  }

  void _wakeFromIdle() {
    if (mounted && _idleBackgroundOnly) {
      setState(() => _idleBackgroundOnly = false);
    }
    _resetIdleTimer();
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (!mounted || !context.read<SettingsService>().idleFadeEnabled) return;
    _idleTimer = Timer(const Duration(minutes: 2), () {
      if (mounted) setState(() => _idleBackgroundOnly = true);
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _wakeFromIdle(),
    child: Actions(
      actions: <Type, Action<Intent>>{
        MoveFocusToSettingsIntent: CallbackAction<MoveFocusToSettingsIntent>(
          onInvoke: (_) => _onUpFromTopRow(),
        ),
        OpenAllAppsIntent: CallbackAction<OpenAllAppsIntent>(
          onInvoke: (_) => _openAllApps(),
        ),
        BackIntent: CallbackAction<BackIntent>(
          onInvoke: (intent) {
            if (_isAllAppsSelected()) {
              _returnHome();
              return null;
            }
            return BackAction(context).invoke(intent);
          },
        ),
      },
      child: FocusTraversalGroup(
        policy: RowByRowTraversalPolicy(),
        child: Stack(
          children: [
            RepaintBoundary(
              child: Consumer<WallpaperService>(
                builder: (_, wallpaperService, __) =>
                    _wallpaper(context, wallpaperService),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _idleBackgroundOnly ? 0 : 1,
                  duration: const Duration(milliseconds: 900),
                  child: const ColoredBox(color: Color(0x66000000)),
                ),
              ),
            ),
            // Full screen, over the wallpaper and under the top bar, so the
            // picture is not cut off by the space the bar reserves.
            Positioned.fill(
              child: RepaintBoundary(
                child: AppSpotlight(
                  focusedApp: _focusedDockApp,
                  store: _spotlights,
                ),
              ),
            ),
            Selector3<
              LauncherState,
              SettingsService,
              WallpaperService,
              (bool, bool, bool)
            >(
              selector: (_, launcherState, settings, wallpaperService) => (
                launcherState.appGridFocused,
                settings.backgroundBlurDisabled,
                wallpaperService.wallpaperVideoFile != null ||
                    wallpaperService.wallpaperVideoUrl != null,
              ),
              builder: (_, data, __) {
                final (appGridFocused, blurDisabled, hasVideoWallpaper) = data;
                if (hasVideoWallpaper) {
                  return const SizedBox.shrink();
                }
                return Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity:
                          !_idleBackgroundOnly &&
                              appGridFocused &&
                              !blurDisabled
                          ? 1
                          : 0,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      child: const CachedBlurLayer(sigma: 10),
                    ),
                  ),
                );
              },
            ),
            // Dims the wallpaper behind All Apps and other tabs; Home stays clear.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _idleBackgroundOnly || _selectedCategoryId == null
                      ? 0
                      : 0.45,
                  duration: _categoryTransitionDuration(
                    toHome: _selectedCategoryId == null,
                  ),
                  curve: _categoryTransitionCurve(
                    toHome: _selectedCategoryId == null,
                  ),
                  child: const ColoredBox(color: Colors.black),
                ),
              ),
            ),
            AnimatedOpacity(
              opacity: _idleBackgroundOnly ? 0 : 1,
              duration: _idleBackgroundOnly
                  ? const Duration(milliseconds: 1200)
                  : const Duration(milliseconds: 550),
              curve: _idleBackgroundOnly
                  ? Curves.easeInOutCubic
                  : Curves.easeOutCubic,
              child: IgnorePointer(
                ignoring: _idleBackgroundOnly,
                child: Consumer<LauncherState>(
                  builder: (_, state, child) => Visibility(
                    replacement: const Center(child: AlternativeLauncherView()),
                    visible: state.launcherVisible,
                    child: child!,
                  ),
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    appBar: FocusAwareAppBar(
                      key: _appBarKey,
                      categories: [
                        ...context.watch<AppsService>().categories.where(
                          (category) => !AppsService.isDockCategory(category),
                        ),
                        // Dock 2 and later sit after All Apps in the tabs.
                        ...context.watch<AppsService>().dockCategories.skip(1),
                      ],
                      selectedCategoryId: _selectedCategoryId,
                      onCategorySelected: (categoryId) {
                        setState(() => _selectedCategoryId = categoryId);
                        if (_scrollController.hasClients) {
                          _scrollController.jumpTo(0);
                        }
                      },
                    ),
                    body:
                        Selector2<
                          AppsService,
                          SettingsService,
                          (bool, int, bool, double, double)
                        >(
                          selector: (_, appsService, settingsService) => (
                            appsService.initialized,
                            appsService.layoutVersion,
                            settingsService.showAppNamesBelowIcons,
                            settingsService.appCardHorizontalSpacing,
                            settingsService.appCardVerticalSpacing,
                          ),
                          builder: (context, data, _) {
                            if (data.$1) {
                              return _animatedCategoryBody(
                                _tvOSLayout(
                                  context,
                                  context.read<AppsService>(),
                                  showAppNames: data.$3,
                                  cardHorizontalSpacing: data.$4,
                                  cardVerticalSpacing: data.$5,
                                ),
                              );
                            } else {
                              return _emptyState(context);
                            }
                          },
                        ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Home -> a category tab (DOWN on the dock) runs 320 ms ease-out; a tab
  /// -> Home (UP or BACK) runs 260 ms ease-in.
  Duration _categoryTransitionDuration({required bool toHome}) =>
      Duration(milliseconds: toHome ? 260 : 320);

  Curve _categoryTransitionCurve({required bool toHome}) =>
      toHome ? Curves.easeInCubic : Curves.easeOutCubic;

  /// Cross-fades Home and category tabs. The incoming page slides up 25% and
  /// fades in; the outgoing page fades out and drifts up 4%. Pages are stacked
  /// top-aligned so neither one is re-centred during the transition. Only the
  /// incoming page can take focus.
  Widget _animatedCategoryBody(Widget content) {
    final toHome = _selectedCategoryId == null;
    final duration = _categoryTransitionDuration(toHome: toHome);
    final curve = _categoryTransitionCurve(toHome: toHome);
    final switchKey = ValueKey<Object>(_selectedCategoryId ?? 'home');
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: duration,
      switchInCurve: curve,
      switchOutCurve: curve,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        alignment: Alignment.topCenter,
        children: [...previousChildren, if (currentChild != null) currentChild],
      ),
      // AnimatedSwitcher rebuilds this closure on every parent build, so
      // outgoing children are also compared against the current key.
      transitionBuilder: (child, animation) {
        final incoming = child.key == switchKey;
        final fade = FadeTransition(opacity: animation, child: child);
        final slide = SlideTransition(
          position: Tween<Offset>(
            begin: incoming ? const Offset(0, 0.25) : const Offset(0, -0.04),
            end: Offset.zero,
          ).animate(animation),
          child: fade,
        );
        return ExcludeFocus(excluding: !incoming, child: slide);
      },
      child: KeyedSubtree(key: switchKey, child: content),
    );
  }

  /// Apple-style Home: a full-bleed hero (first Watch Next artwork over the
  /// wallpaper) with Dock 1 pinned to the bottom. Dock 2+ and the Watch Next
  /// row are not drawn here; their code is kept and they stay reachable from
  /// All Apps.
  Widget _homeLayout(
    BuildContext context,
    AppsService appsService,
    (Category, List<App>)? dock,
  ) {
    return Consumer<WatchNextService>(
      builder: (context, watchNext, _) {
        final artworkUri = watchNext.hasVisibleSection
            ? watchNext.items.firstOrNull?.artworkUri
            : null;
        watchNext.ensurePosterLoaded(artworkUri);
        return Stack(
          fit: StackFit.expand,
          children: [
            HomeHero(artwork: watchNext.getCachedPoster(artworkUri)),
            // Tints the hero behind the dock, not the tiles. Apps that show a
            // spotlight image get no glow.
            DockShelfGlow(
              focusedApp: _focusedDockApp,
              skip: (pkg) => _spotlights.fileFor(pkg) != null,
              refresh: _spotlights,
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: _kDockOuterPadding,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dock != null && dock.$2.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 20, bottom: 12),
                        child: DockShelfTitle(focusedApp: _focusedDockApp),
                      ),
                    dock == null || dock.$2.isEmpty
                        ? Center(child: _emptyDockPrompt(context))
                        : Shortcuts(
                            // Only Dock 1 tiles see this; DOWN leaves the dock.
                            shortcuts: const {
                              SingleActivator(LogicalKeyboardKey.arrowDown):
                                  OpenAllAppsIntent(),
                            },
                            child: Focus(
                              canRequestFocus: false,
                              skipTraversal: true,
                              // Focus leaving the dock (UP or DOWN) clears the title and glow.
                              onFocusChange: (hasFocus) {
                                if (!hasFocus) _focusedDockApp.value = null;
                              },
                              child: KeyedSubtree(
                                key: _dockKey,
                                child: _dock(
                                  context,
                                  dock.$1,
                                  dock.$2,
                                  appsService,
                                  handleUpNavigationToSettings: true,
                                  onAppFocusChanged: (app) =>
                                      _focusedDockApp.value = app,
                                ),
                              ),
                            ),
                          ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Category? _allAppsCategory() =>
      context.read<AppsService>().categories.firstWhereOrNull(
        (category) =>
            category.name == 'All Apps' && category.type == CategoryType.grid,
      );

  bool _isAllAppsSelected() {
    final allApps = _allAppsCategory();
    return allApps != null && allApps.id == _selectedCategoryId;
  }

  bool _isAllApps(Category category) =>
      category.name == 'All Apps' && category.type == CategoryType.grid;

  /// All Apps uses the dock's column count so its rows match the dock's tiles;
  /// other grids keep their own setting.
  int _gridColumns(Category category) =>
      _isAllApps(category) ? maxNonScrollingDockApps : category.columnsCount;

  void _openAllApps() {
    final allApps = _allAppsCategory();
    if (allApps == null) return;
    setState(() => _selectedCategoryId = allApps.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      // Focus only the incoming page; retry if its tiles are not laid out yet.
      if (!_focusFirstAppCard()) _focusFirstAppCardWhenReady();
    });
  }

  void _returnHome() {
    setState(() => _selectedCategoryId = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_focusFirstAppCard()) _focusFirstAppCardWhenReady();
    });
  }

  void _onUpFromTopRow() {
    // UP on the top row of All Apps returns to Home (focus lands on the dock).
    // On Home, and on other tabs, UP still goes to the top bar.
    if (_isAllAppsSelected()) {
      _returnHome();
      return;
    }
    _appBarKey.currentState?.focusSettings();
  }

  /// Focuses the top-left visible app tile in the current scope (Dock 1 on
  /// Home, the first tile of the grid on a category tab).
  /// Returns true when a tile was focused.
  bool _focusFirstAppCard() {
    if (!mounted) return false;
    final tiles = FocusScope.of(context).traversalDescendants.where((node) {
      if (!node.canRequestFocus || node.context == null) return false;
      return node.context!.findAncestorStateOfType<State<AppCard>>() != null;
    }).toList();
    if (tiles.isEmpty) return false;
    tiles.sort((a, b) {
      final dy = a.rect.top.compareTo(b.rect.top);
      return dy != 0 ? dy : a.rect.left.compareTo(b.rect.left);
    });
    tiles.first.requestFocus();
    return true;
  }

  /// Boot focus: the tiles may not exist yet, so retry for up to 3 seconds.
  void _focusFirstAppCardWhenReady([int attempt = 0]) {
    if (!mounted || _focusFirstAppCard()) return;
    if (attempt >= 20) return;
    Future<void>.delayed(const Duration(milliseconds: 150), () {
      _focusFirstAppCardWhenReady(attempt + 1);
    });
  }

  void _setAppGridFocused(bool focused) {
    context.read<LauncherState>().setAppGridFocused(focused);
  }

  void _onAppGridFocused({VoidCallback? onFirstSectionFocused}) {
    _setAppGridFocused(true);
    onFirstSectionFocused?.call();
  }

  void _onHomeSectionFocused() {
    _setAppGridFocused(false);
  }

  void _onWatchNextFocused() {
    _setAppGridFocused(false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealWatchNextRow();
    });
    // The optional auto-hiding app bar finishes resizing after focus moves.
    // Recheck once that animation has settled so the card cannot remain
    // partially above the final viewport.
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (mounted) _revealWatchNextRow();
    });
  }

  Widget _tvOSLayout(
    BuildContext context,
    AppsService appsService, {
    required bool showAppNames,
    required double cardHorizontalSpacing,
    required double cardVerticalSpacing,
  }) {
    final dockCategories = appsService.dockCategories;
    final favoritesCategory = dockCategories.firstOrNull;
    final showingHome = _selectedCategoryId == null;
    final showingFavorites =
        favoritesCategory != null &&
        _selectedCategoryId == favoritesCategory.id;
    final configuredDocks = dockCategories
        .map(
          (dock) => (
            dock,
            dock.applications
                .where(
                  (app) => !app.hidden && !_isThisLauncher(app.packageName),
                )
                .toList(growable: false),
          ),
        )
        .toList(growable: false);
    final configuredFavorites =
        configuredDocks.firstOrNull?.$2 ?? const <App>[];
    // Only real Dock members are rendered here. Showing All Apps as a visual
    // fallback makes the menu and reorder controls operate on the wrong list.
    final homeDocks = showingHome
        ? configuredDocks
        : const <(Category, List<App>)>[];
    final favoriteApps = showingHome ? configuredFavorites : const <App>[];

    final otherSections = appsService.launcherSections.where((section) {
      // Home is a fixed, single-screen composition: header, Watch Next and
      // Dock. Additional categories remain available from their top tabs.
      if (showingHome) return false;
      if (section is Category && section.name == 'Favorites') {
        return showingFavorites;
      }
      return section is Category && section.id == _selectedCategoryId;
    }).toList();
    // Dock 2+ are not in launcherSections; render the selected one as a tab.
    final selectedDock = dockCategories
        .skip(1)
        .firstWhereOrNull((dock) => dock.id == _selectedCategoryId);
    if (selectedDock != null &&
        !otherSections.any((section) => section.id == selectedDock.id)) {
      otherSections.add(selectedDock);
    }

    final showWatchNextSection =
        showingHome &&
        context.select<SettingsService, bool>((s) => s.showWatchNextSection);
    final watchNextVisible = context.select<WatchNextService, bool>(
      (s) => s.hasVisibleSection,
    );
    final reserveWatchNextSpace = showWatchNextSection && watchNextVisible;

    if (otherSections.isEmpty && !showingHome) {
      return showingFavorites
          ? _emptyState(context, message: 'Add favorites in Settings')
          : _emptyState(context);
    }

    if (showingHome) {
      return _homeLayout(context, appsService, configuredDocks.firstOrNull);
    }

    final hasRowsBelowDock = otherSections.isNotEmpty || homeDocks.length > 1;

    return CustomScrollView(
      controller: _scrollController,
      physics: showingHome && !hasRowsBelowDock
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      slivers: [
        if (showingHome || favoriteApps.isNotEmpty || showWatchNextSection) ...[
          SliverToBoxAdapter(
            child: SizedBox(
              height:
                  MediaQuery.of(context).size.height -
                  MediaQuery.of(context).padding.top -
                  kToolbarHeight -
                  (reserveWatchNextSpace ? 480 : 150),
            ),
          ),
          if (showWatchNextSection)
            SliverToBoxAdapter(
              child: KeyedSubtree(
                key: _watchNextKey,
                child: Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: WatchNextRow(
                    isFirstSection: false,
                    isAboveDock: true,
                    onItemFocused: _onWatchNextFocused,
                  ),
                ),
              ),
            ),
          for (final indexedDock in homeDocks.indexed)
            SliverToBoxAdapter(
              child: KeyedSubtree(
                key: indexedDock.$1 == 0 ? _dockKey : null,
                child: Padding(
                  padding: _kDockOuterPadding,
                  child: _dock(
                    context,
                    indexedDock.$2.$1,
                    indexedDock.$2.$2,
                    appsService,
                    showTitle: homeDocks.length > 1,
                    handleUpNavigationToSettings:
                        indexedDock.$1 == 0 && !reserveWatchNextSpace,
                  ),
                ),
              ),
            ),
          if (showingHome && homeDocks.every((dock) => dock.$2.isEmpty))
            SliverToBoxAdapter(child: _emptyDockPrompt(context)),
        ],
        ..._buildSectionSlivers(
          otherSections,
          firstCategoryAlreadyFound: favoriteApps.isNotEmpty,
          showAppNames: showAppNames,
          cardHorizontalSpacing: cardHorizontalSpacing,
          cardVerticalSpacing: cardVerticalSpacing,
          onFirstSectionFocused: !showingHome && favoriteApps.isNotEmpty
              ? _scrollDockToTop
              : null,
          dockRowHeight: favoritesCategory?.rowHeight ?? Category.RowHeight,
          dockCategory: favoritesCategory,
          dockApps: configuredFavorites,
        ),
        SliverToBoxAdapter(child: SizedBox(height: hasRowsBelowDock ? 48 : 0)),
      ],
    );
  }

  Widget _emptyDockPrompt(BuildContext context) => Padding(
    padding: _kDockOuterPadding,
    child: Center(
      child: SizedBox(
        width: 560,
        height: 100,
        child: OutlinedButton.icon(
          autofocus: true,
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('Add apps to Dock'),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const SettingsPanel(
              initialRoute: ApplicationsPanelPage.dockRouteName,
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _buildSectionSlivers(
    List<LauncherSection> sections, {
    bool firstCategoryAlreadyFound = false,
    required bool showAppNames,
    required double cardHorizontalSpacing,
    required double cardVerticalSpacing,
    VoidCallback? onFirstSectionFocused,
    required int dockRowHeight,
    Category? dockCategory,
    List<App> dockApps = const [],
  }) {
    final List<Widget> slivers = [];
    bool firstCategoryFound = firstCategoryAlreadyFound;
    bool firstBuiltSectionFound = false;

    for (final section in sections) {
      final Key sectionKey = Key(section.id.toString());

      if (section is LauncherSpacer) {
        slivers.add(
          SliverToBoxAdapter(
            key: sectionKey,
            child: SizedBox(height: section.height.toDouble()),
          ),
        );
        continue;
      }

      final category = section as Category;
      // This launcher's own tile is hidden here too (docks already hide it);
      // its settings stay reachable from the top bar.
      final visibleApps = category.applications
          .where((app) => !_isThisLauncher(app.packageName))
          .toList(growable: false);
      // All Apps opens from the dock, so it starts with the dock's apps in the
      // dock's order, then the rest in All Apps' own order.
      final leadingDockApps = _isAllApps(category)
          ? _dockAppsIn(visibleApps, dockApps)
          : const <App>[];
      final filteredApps = leadingDockApps.isEmpty
          ? visibleApps
          : [
              ...leadingDockApps,
              ...visibleApps.where(
                (app) => !leadingDockApps.any(
                  (dockApp) => dockApp.packageName == app.packageName,
                ),
              ),
            ];
      if (filteredApps.isEmpty) continue;

      final bool isFirstSection = !firstCategoryFound;
      if (isFirstSection) firstCategoryFound = true;
      final onAppFocused = !firstBuiltSectionFound
          ? () =>
                _onAppGridFocused(onFirstSectionFocused: onFirstSectionFocused)
          : () => _onAppGridFocused();
      firstBuiltSectionFound = true;

      slivers.add(
        SliverToBoxAdapter(
          child: Selector<SettingsService, bool>(
            selector: (context, service) => service.showCategoryTitles,
            builder: (context, showTitle, _) {
              if (showTitle) {
                return Padding(
                  padding: const EdgeInsets.only(left: 40, bottom: 8, top: 8),
                  child: Text(
                    category.name,
                    style: Theme.of(context).textTheme.titleLarge!.copyWith(
                      shadows: const [
                        Shadow(
                          color: Colors.black54,
                          offset: Offset(1, 1),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      switch (category.type) {
        case CategoryType.row:
          slivers.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(
                  left: kLauncherSectionHorizontalPadding,
                  right: kLauncherSectionHorizontalPadding,
                  bottom: 8,
                ),
                child: CategoryRow(
                  key: sectionKey,
                  category: category,
                  applications: filteredApps,
                  isFirstSection: isFirstSection,
                  showTitle: false,
                  onAppFocused: onAppFocused,
                ),
              ),
            ),
          );
          break;
        case CategoryType.grid:
          final gridColumns = _gridColumns(category);
          final isAllApps = _isAllApps(category);
          final gridContentWidth =
              MediaQuery.sizeOf(context).width -
              2 * kLauncherSectionHorizontalPadding;
          // All Apps matches the dock: the same tile width (capped as the dock
          // caps it) and height, centred so its columns line up with the dock's.
          final dockTileWidth = min(
            CategoryRow.maxEvenDockTileWidth,
            gridContentWidth / maxNonScrollingDockApps,
          );
          final allAppsInset = isAllApps
              ? (gridContentWidth - dockTileWidth * maxNonScrollingDockApps) / 2
              : 0.0;
          final gridAspectRatio = showAppNames
              ? appCardGridAspectRatio(gridContentWidth, category.columnsCount)
              : kAppCardAspectRatio;
          final gridDelegate = isAllApps
              ? SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: maxNonScrollingDockApps,
                  mainAxisExtent:
                      dockRowHeight.toDouble() +
                      (showAppNames ? kAppNameLabelHeight : 0),
                  mainAxisSpacing: cardVerticalSpacing,
                  crossAxisSpacing: 0,
                )
              : SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: category.columnsCount,
                  childAspectRatio: gridAspectRatio,
                  mainAxisSpacing: cardVerticalSpacing,
                  crossAxisSpacing: 0,
                );
          slivers.add(
            SliverPadding(
              padding: EdgeInsets.only(
                left: kLauncherSectionHorizontalPadding + allAppsInset,
                right: kLauncherSectionHorizontalPadding + allAppsInset,
                bottom: 8,
              ),
              sliver: SliverGrid(
                key: sectionKey,
                gridDelegate: gridDelegate,
                delegate: SliverChildBuilderDelegate(
                  childCount: filteredApps.length,
                  findChildIndexCallback: (Key key) {
                    final valueKey = key as ValueKey<String>;
                    final index = filteredApps.indexWhere(
                      (app) => app.packageName == valueKey.value,
                    );
                    return index >= 0 ? index : null;
                  },
                  (context, index) => Padding(
                    key: Key(filteredApps[index].packageName),
                    padding: EdgeInsets.symmetric(
                      horizontal: cardHorizontalSpacing,
                      // Dock tiles have no vertical padding; match them exactly.
                      vertical: isAllApps ? 0 : cardVerticalSpacing,
                    ),
                    child: AppCard(
                      category: category,
                      application: filteredApps[index],
                      autofocus: index == 0,
                      handleUpNavigationToSettings:
                          isFirstSection && index < gridColumns,
                      enforceAspectRatio: false,
                      onFocused: index < gridColumns ? onAppFocused : null,
                      ensureVisibleOnFocus: index >= gridColumns,
                      onlyScrollWhenNearBottom: true,
                      onMove: (direction) => _onGridMove(
                        context,
                        category,
                        index,
                        direction,
                        filteredApps,
                        dockCategory: leadingDockApps.isEmpty
                            ? null
                            : dockCategory,
                        dockAppCount: leadingDockApps.length,
                      ),
                      onMoveEnd: () => context
                          .read<AppsService>()
                          .saveApplicationOrderInCategory(category),
                    ),
                  ),
                ),
              ),
            ),
          );
          break;
      }
    }

    return slivers;
  }

  Future<void> _scrollDockToTop() async {
    final targetOffset = _dockTopScrollOffset();
    if (targetOffset == null) {
      return;
    }

    final position = _scrollController.position;
    if ((targetOffset - position.pixels).abs() < 16) {
      return;
    }

    await _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
    );
  }

  Future<void> _revealWatchNextRow() async {
    final watchContext = _watchNextKey.currentContext;
    final renderObject = watchContext?.findRenderObject();
    if (!_scrollController.hasClients || renderObject == null) {
      return;
    }

    final viewport = RenderAbstractViewport.of(renderObject);
    final position = _scrollController.position;
    const watchNextTopClearance = 48.0;
    final targetOffset =
        (viewport.getOffsetToReveal(renderObject, 0).offset -
                watchNextTopClearance)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((targetOffset - position.pixels).abs() < 4) {
      return;
    }

    await _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
    );
  }

  double? _dockTopScrollOffset() {
    final dockContext = _dockKey.currentContext;
    final renderObject = dockContext?.findRenderObject();
    if (!_scrollController.hasClients || renderObject == null) {
      return null;
    }

    final viewport = RenderAbstractViewport.of(renderObject);
    final position = _scrollController.position;
    return viewport
        .getOffsetToReveal(renderObject, 0)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  // TO DO : refractor duplicate _onMove code
  void _onGridMove(
    BuildContext context,
    Category category,
    int index,
    AxisDirection direction,
    List<App> filteredApps, {
    Category? dockCategory,
    int dockAppCount = 0,
  }) {
    final columns = _gridColumns(category);
    final currentRow = (index / columns).floor();
    final totalRows = ((filteredApps.length - 1) / columns).floor();

    int? newIndex;
    switch (direction) {
      case AxisDirection.up:
        if (currentRow > 0) newIndex = index - columns;
        break;
      case AxisDirection.right:
        if (index < filteredApps.length - 1) newIndex = index + 1;
        break;
      case AxisDirection.down:
        if (currentRow < totalRows)
          newIndex = min(index + columns, filteredApps.length - 1);
        break;
      case AxisDirection.left:
        if (index > 0) newIndex = index - 1;
        break;
    }

    if (newIndex != null) {
      // In All Apps the leading dock apps reorder the dock itself, so both
      // stay in the same order. Apps cannot move across that boundary.
      final inDockPart = index < dockAppCount;
      if (inDockPart != (newIndex < dockAppCount)) return;
      final target = inDockPart && dockCategory != null
          ? dockCategory
          : category;
      final appsService = context.read<AppsService>();
      final movingApp = filteredApps[index];
      final targetApps = target.applications;
      final realOldIndex = targetApps.indexWhere(
        (app) => app.packageName == movingApp.packageName,
      );
      final realNewIndex = targetApps.indexWhere(
        (app) => app.packageName == filteredApps[newIndex!].packageName,
      );
      if (realOldIndex >= 0 && realNewIndex >= 0) {
        appsService.reorderApplication(target, realOldIndex, realNewIndex);
        appsService.setPendingReorderFocus(movingApp.packageName, category.id);
      }
    }
  }

  Widget _dock(
    BuildContext context,
    Category category,
    List<App> apps,
    AppsService appsService, {
    required bool handleUpNavigationToSettings,
    bool showTitle = false,
    ValueChanged<App>? onAppFocusChanged,
  }) {
    final backdropDisabled = context.select<SettingsService, bool>(
      (s) => s.dockBackdropFilterDisabled,
    );
    final darkBackground = context.select<SettingsService, bool>(
      (s) => s.dockDarkBackground,
    );
    final shadowEnabled = context.select<SettingsService, bool>(
      (s) => s.dockShadowEnabled,
    );
    final showDockTitle =
        showTitle &&
        context.select<SettingsService, bool>((s) => s.showCategoryTitles);

    const dockBorderRadius = 24.0;
    final borderRadius = BorderRadius.circular(dockBorderRadius);

    final content = Container(
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: darkBackground
            ? Colors.black.withOpacity(0.3)
            : Colors.white.withOpacity(0.1),
        borderRadius: borderRadius,
        border: Border.all(
          color: darkBackground
              ? Colors.black.withOpacity(0.15)
              : Colors.white.withOpacity(0.15),
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showDockTitle)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Text(
                appsService.dockDisplayName(category),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          if (apps.isEmpty)
            SizedBox(
              height: category.rowHeight.toDouble(),
              child: Center(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add_circle_outline),
                  label: Text(
                    'Add apps to ${appsService.dockDisplayName(category)}',
                  ),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const SettingsPanel(
                      initialRoute: ApplicationsPanelPage.dockRouteName,
                    ),
                  ),
                ),
              ),
            )
          else
            CategoryRow(
              category: category,
              applications: apps,
              evenlyDistribute: true,
              isFirstSection: handleUpNavigationToSettings,
              showTitle: false,
              onAppFocused: _onHomeSectionFocused,
              onAppFocusChanged: onAppFocusChanged,
            ),
        ],
      ),
    );

    return Center(
      // Size to the dock so Home can pin it to the bottom.
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: shadowEnabled
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          clipBehavior: Clip.antiAlias,
          child: backdropDisabled
              ? content
              : CachedBlurBackdrop(sigma: 5, child: content),
        ),
      ),
    );
  }

  /// The dock's apps that are also in [apps], in the dock's order.
  List<App> _dockAppsIn(List<App> apps, List<App> dockApps) => dockApps
      .where(
        (dockApp) => apps.any((app) => app.packageName == dockApp.packageName),
      )
      .toList(growable: false);

  bool _isThisLauncher(String packageName) =>
      packageName == 'ca.goodtools.goodtvlauncher' ||
      packageName == 'ca.goodtools.goodtvlauncher.debug';

  Widget _wallpaper(BuildContext context, WallpaperService wallpaperService) {
    final screenSize = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final videoUrl = wallpaperService.wallpaperVideoUrl;
    final videoFile = wallpaperService.wallpaperVideoFile;
    final image = wallpaperService.wallpaper;
    final gradient = wallpaperService.gradient.gradient;
    final revision = wallpaperService.wallpaperRevision;
    final onEnding = wallpaperService.advanceVideoOnCompletion
        ? (Duration remaining) {
            if (wallpaperService.wallpaperRevision == revision) {
              final delay = remaining > wallpaperCrossfadeDuration
                  ? remaining - wallpaperCrossfadeDuration
                  : Duration.zero;
              wallpaperService.nextRemoteWallpaper(
                transitionAt: DateTime.now().add(delay),
              );
            }
          }
        : null;
    return WallpaperTransition(
      sourceKey: (revision, videoUrl, videoFile?.path, image, gradient),
      startAt: wallpaperService.transitionAt,
      fallback: _CachedGradientBackground(gradient: gradient),
      builder: (context, onReady, onFailed, playing) {
        if (videoUrl != null) {
          final uri = Uri.parse(videoUrl);
          return SizedBox(
            width: screenSize.width,
            height: screenSize.height,
            child: uri.scheme == 'file'
                ? WallpaperVideoBackground.file(
                    File.fromUri(uri),
                    onReady: onReady,
                    onFailed: onFailed,
                    onEnding: onEnding,
                    playing: playing,
                    key: ValueKey('background_local_video_$revision'),
                  )
                : WallpaperVideoBackground.network(
                    videoUrl,
                    onReady: onReady,
                    onFailed: onFailed,
                    onEnding: onEnding,
                    playing: playing,
                    key: ValueKey("background_network_video_$revision"),
                  ),
          );
        }
        if (videoFile != null) {
          return SizedBox(
            width: screenSize.width,
            height: screenSize.height,
            child: WallpaperVideoBackground.file(
              videoFile,
              onReady: onReady,
              onFailed: onFailed,
              playing: playing,
              key: ValueKey("background_video_$revision"),
            ),
          );
        }
        if (image != null) {
          return Image(
            image: ResizeImage(image, width: (screenSize.width * dpr).round()),
            key: ValueKey("background_$revision"),
            fit: BoxFit.cover,
            frameBuilder: (context, child, frame, synchronouslyLoaded) {
              if (synchronouslyLoaded || frame != null) onReady();
              return child;
            },
            errorBuilder: (context, error, stack) {
              onFailed();
              return const SizedBox.expand();
            },
            filterQuality: FilterQuality.high,
            height: screenSize.height,
            width: screenSize.width,
          );
        } else {
          onReady();
          return _CachedGradientBackground(
            key: const Key("background"),
            gradient: gradient,
          );
        }
      },
    );
  }

  Widget _emptyState(BuildContext context, {String? message}) {
    final localizations = AppLocalizations.of(context)!;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (message == null) const CircularProgressIndicator(),
          if (message == null) const SizedBox(height: 16),
          if (message != null)
            const Icon(Icons.star_border, size: 54, color: Colors.white70),
          if (message != null) const SizedBox(height: 16),
          Text(
            message ?? localizations.loading,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ],
      ),
    );
  }
}

/// Renders a [Gradient] once into a rasterized [ui.Image] and blits it as a
/// texture instead of evaluating the gradient shader every frame.
///
/// On low-end GPUs (e.g. Android TV sticks) a full-screen live gradient is
/// noticeably more expensive to raster than a cached texture, so this keeps the
/// background as cheap as a static image wallpaper.
class _CachedGradientBackground extends StatefulWidget {
  final Gradient gradient;

  const _CachedGradientBackground({super.key, required this.gradient});

  @override
  State<_CachedGradientBackground> createState() =>
      _CachedGradientBackgroundState();
}

class _CachedGradientBackgroundState extends State<_CachedGradientBackground> {
  ui.Image? _image;
  Size _renderedSize = Size.zero;
  Gradient? _renderedGradient;
  bool _rendering = false;

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _render(Size size) async {
    if (_rendering) {
      return;
    }
    _rendering = true;
    final recorder = ui.PictureRecorder();
    final rect = Offset.zero & size;
    Canvas(
      recorder,
    ).drawRect(rect, Paint()..shader = widget.gradient.createShader(rect));
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.round(),
      size.height.round(),
    );
    picture.dispose();
    _rendering = false;
    if (!mounted) {
      image.dispose();
      return;
    }
    setState(() {
      _image?.dispose();
      _image = image;
      _renderedSize = size;
      _renderedGradient = widget.gradient;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final needsRender =
            size != _renderedSize || widget.gradient != _renderedGradient;
        if (needsRender && size.width > 0 && size.height > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                (size != _renderedSize ||
                    widget.gradient != _renderedGradient)) {
              _render(size);
            }
          });
        }
        final image = _image;
        if (image != null && !needsRender) {
          return RawImage(
            image: image,
            width: size.width,
            height: size.height,
            fit: BoxFit.fill,
          );
        }
        // First frame (and while re-rendering): paint the gradient live once to avoid a flash.
        return DecoratedBox(
          decoration: BoxDecoration(gradient: widget.gradient),
        );
      },
    );
  }
}
