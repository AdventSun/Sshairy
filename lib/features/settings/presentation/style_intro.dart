import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/popup.dart';
import '../../../design/style_preview.dart';
import '../../../design/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../application/star_prompt.dart';
import '../application/style_intro.dart';
import '../settings.dart';

/// Floats the one-time interface style intro on the first launch after the update (docs/UI.md §5): non-blocking,
/// no scrim, never over a dialog or route, and out of the way of the Star reminder.
class StyleIntroHost extends ConsumerStatefulWidget {
  const StyleIntroHost({
    super.key,
    required this.child,
    this.enabled = true,
    this.retryInterval = const Duration(seconds: 2),
  });

  final Widget child;
  final bool enabled;
  final Duration retryInterval;

  @override
  ConsumerState<StyleIntroHost> createState() => _StyleIntroHostState();
}

class _StyleIntroHostState extends ConsumerState<StyleIntroHost> with WidgetsBindingObserver {
  Timer? _timer;
  var _resumed = true;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled || ref.read(styleIntroProvider).answered) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _resumed = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    // Right after the first frame; retried while a dialog or the background is in the way.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
    _timer = Timer.periodic(widget.retryInterval, (_) => _tick());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _resumed = state == AppLifecycleState.resumed;

  void _tick() {
    if (!mounted) return;
    final state = ref.read(styleIntroProvider);
    if (state.answered || state.visible) {
      _stop();
      return;
    }
    if (!_resumed) return;
    final canShow = (ModalRoute.of(context)?.isCurrent ?? true) && !ref.read(starPromptProvider).visible;
    ref.read(styleIntroProvider.notifier).offer(canShow: canShow);
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void dispose() {
    if (_timer != null) _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Stack(fit: StackFit.expand, children: [widget.child, const _StyleIntroOverlay()]);
  }
}

class _StyleIntroOverlay extends ConsumerStatefulWidget {
  const _StyleIntroOverlay();

  @override
  ConsumerState<_StyleIntroOverlay> createState() => _StyleIntroOverlayState();
}

class _StyleIntroOverlayState extends ConsumerState<_StyleIntroOverlay> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: Motion.panel)
    ..addStatusListener((s) {
      if (s.isDismissed && mounted) setState(() {});
    });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(styleIntroProvider.select((s) => s.visible), (previous, next) {
      final duration = Motion.overlay(context, Motion.panel);
      _controller.duration = duration;
      _controller.reverseDuration = duration == Duration.zero ? Duration.zero : Motion.normal;
      next ? _controller.forward() : _controller.reverse();
    });
    final visible = ref.watch(styleIntroProvider.select((s) => s.visible));
    if (!visible && _controller.isDismissed) return const SizedBox.shrink();
    final selected = ref.watch(settingsProvider.select((s) => s.interfaceStyle));
    final notifier = ref.read(styleIntroProvider.notifier);
    final level = Motion.levelOf(context);
    final offset = level == MotionLevel.full ? const Offset(0, 10) : Offset.zero;
    final card = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: StyleIntroCard(
        selected: selected,
        onSelect: (style) => unawaited(notifier.select(style)),
        onDone: () => unawaited(notifier.dismiss()),
      ),
    );
    final animated = AnimatedBuilder(
      animation: _controller,
      child: RepaintBoundary(child: card),
      builder: (context, child) {
        final t = Motion.eased(_controller).clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: offset * (1 - t), child: child),
        );
      },
    );
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Positioned(
      left: compact ? Space.md : null,
      right: compact ? Space.md : Space.lg,
      bottom: compact ? MediaQuery.paddingOf(context).bottom + 72 : Space.lg,
      child: IgnorePointer(
        ignoring: !visible,
        child: compact ? Align(alignment: Alignment.bottomCenter, child: animated) : animated,
      ),
    );
  }
}

/// All interface styles side by side in the current palette; tapping any card switches live before closing.
class StyleIntroCard extends StatelessWidget {
  const StyleIntroCard({super.key, required this.selected, required this.onSelect, required this.onDone});

  final InterfaceStyle selected;
  final ValueChanged<InterfaceStyle> onSelect;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = StyleTokens.of(context);
    final cardRadius = tokens.glassRadius(Radii.card);
    Widget preview(InterfaceStyle style) {
      final active = style == selected;
      final border = BoxDecoration(
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(color: active ? scheme.primary : scheme.outlineVariant, width: active ? 2 : 1),
      );
      final inner = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StylePreview(style, height: 56),
          const SizedBox(height: Space.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (active) ...[Icon(AppIcons.check_rounded, size: 13, color: scheme.primary), const SizedBox(width: 3)],
              Flexible(
                child: Text(
                  style.label(l),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: active ? scheme.primary : scheme.onSurfaceVariant,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      );
      final tile = tokens.layered
          ? Container(
              foregroundDecoration: active ? border : null,
              child: RaisedSurface(radius: Radii.card, padding: const EdgeInsets.all(6), child: inner),
            )
          : Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(Radii.card)),
              foregroundDecoration: border,
              child: inner,
            );
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          inMutuallyExclusiveGroup: true,
          label: style.label(l),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onSelect(style), child: tile),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      child: PopupSurface(
        radius: Radii.panel,
        padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg, Space.md, Space.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(l.styleIntroTitle, style: theme.textTheme.titleSmall)),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: l.close,
                    onPressed: onDone,
                    icon: Icon(AppIcons.close, size: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.xs),
            Padding(
              padding: const EdgeInsets.only(right: Space.sm),
              child: Text(l.styleIntroBody, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ),
            const SizedBox(height: Space.md),
            Padding(
              padding: const EdgeInsets.only(right: Space.sm),
              child: Row(
                children: [
                  for (final (i, style) in InterfaceStyle.values.indexed) ...[
                    if (i > 0) const SizedBox(width: Space.sm),
                    preview(style),
                  ],
                ],
              ),
            ),
            const SizedBox(height: Space.md),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [FilledButton(onPressed: onDone, child: Text(l.styleIntroDone))],
            ),
          ],
        ),
      ),
    );
  }
}
