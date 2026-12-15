import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// For forms whose text fields float their label inside the box: those fields and [AppSelect]s below share one
/// height, a little taller than [AppFormField.height] so the floating label fits.
class FloatingLabelFields extends StatelessWidget {
  const FloatingLabelFields({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _FloatingLabelScope(
    child: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final line = TextPainter(
          text: TextSpan(text: ' ', style: theme.textTheme.bodyLarge),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        // An outlined label floats on the border, so the input line and its padding make up the whole height.
        final inset = max(2.0, (AppFormField.height(context) - line.preferredLineHeight) / 2);
        line.dispose();
        return Theme(
          data: theme.copyWith(
            inputDecorationTheme: theme.inputDecorationTheme.copyWith(
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: inset),
            ),
          ),
          child: child,
        );
      },
    ),
  );
}

class _FloatingLabelScope extends InheritedWidget {
  const _FloatingLabelScope({required super.child});

  @override
  bool updateShouldNotify(_FloatingLabelScope oldWidget) => false;
}

/// Shared label placement and visible field geometry in settings forms.
class AppFormField extends StatelessWidget {
  const AppFormField({super.key, required this.label, required this.child, this.helperText});

  final String label;
  final Widget child;
  final String? helperText;

  static double height(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium!;
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * (style.height ?? 1.5);
    // Matches AppSelect's painted box: rounded text line, vertical inset and border.
    final base = max(WorkspaceSize.control, line.ceilToDouble() + Space.sm + 2);
    return context.dependOnInheritedWidgetOfExactType<_FloatingLabelScope>() == null ? base : base + Space.xs;
  }

  static double radius(BuildContext context) => StyleTokens.of(context).glass ? 14.0 : Radii.control;

  static Color fill(BuildContext context, {bool enabled = true}) {
    if (!enabled) return BrandPalette.of(context).disabledSurface;
    final tokens = StyleTokens.of(context);
    return tokens.layered ? tokens.sunkenFill : Theme.of(context).colorScheme.surface;
  }

  static BorderSide border(
    BuildContext context, {
    bool enabled = true,
    bool focused = false,
    bool error = false,
    bool hovered = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = StyleTokens.of(context);
    return BorderSide(
      color: !enabled
          ? scheme.outlineVariant
          : error
          ? scheme.error
          : focused
          ? scheme.primary
          : hovered
          ? scheme.outline
          : tokens.layered
          ? tokens.fieldBorder
          : scheme.outlineVariant,
      width: enabled && focused ? 1.5 : 1,
    );
  }

  static InputDecoration decoration(BuildContext context) => InputDecoration(
    isDense: true,
    constraints: BoxConstraints(minHeight: height(context)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
    // InputDecorator's outer minHeight does not stretch its painted container.
    suffixIcon: SizedBox(width: 10, height: height(context)),
    suffixIconConstraints: const BoxConstraints(minWidth: 10, minHeight: 0),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = StyleTokens.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final fieldRadius = BorderRadius.circular(radius(context));
    OutlineInputBorder outline({bool enabled = true, bool focused = false, bool error = false}) {
      final side = border(context, enabled: enabled, focused: focused, error: error);
      if (!tokens.layered || !enabled) {
        return OutlineInputBorder(borderRadius: fieldRadius, borderSide: side);
      }
      return SunkenInputBorder(
        borderRadius: fieldRadius,
        borderSide: side,
        ring: focused || error ? null : tokens.sunkenRing,
        shade: tokens.sunkenShade,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: style)),
        const SizedBox(height: Space.xs),
        Theme(
          data: theme.copyWith(
            textTheme: theme.textTheme.copyWith(bodyLarge: theme.textTheme.bodyMedium),
            inputDecorationTheme: theme.inputDecorationTheme.copyWith(
              fillColor: WidgetStateColor.resolveWith(
                (states) => fill(context, enabled: !states.contains(WidgetState.disabled)),
              ),
              border: outline(),
              enabledBorder: outline(),
              disabledBorder: outline(enabled: false),
              focusedBorder: outline(focused: true),
              errorBorder: outline(error: true),
              focusedErrorBorder: outline(focused: true, error: true),
            ),
          ),
          child: Semantics(label: label, child: child),
        ),
        if (helperText != null) ...[const SizedBox(height: Space.xs), Text(helperText!, style: style)],
      ],
    );
  }
}

/// Sunken well surface shared by non-text form controls ([AppFieldButton], [AppSelect], shortcut capture).
class AppFieldSurface extends StatelessWidget {
  const AppFieldSurface({
    super.key,
    required this.child,
    this.fieldKey,
    this.enabled = true,
    this.focused = false,
    this.error = false,
    this.hovered = false,
    this.width,
    this.height,
    this.minWidth = 0,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: Space.xs),
    this.alignment,
  });

  final Widget child;
  final Key? fieldKey;
  final bool enabled, focused, error, hovered;
  final double? width, height;
  final double minWidth;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) {
    final tokens = StyleTokens.of(context);
    final fieldRadius = AppFormField.radius(context);
    final borderRadius = BorderRadius.circular(fieldRadius);
    final side = AppFormField.border(context, enabled: enabled, focused: focused, error: error, hovered: hovered);
    final sunken = tokens.layered && enabled;
    final etchedRing = sunken && !focused && !error && !hovered;
    final minHeight = height ?? AppFormField.height(context);
    return CustomPaint(
      foregroundPainter: sunken
          ? SunkenRingPainter(
              radius: fieldRadius,
              ring: etchedRing ? tokens.sunkenRing : null,
              shade: tokens.sunkenShade,
              inset: side.width,
            )
          : null,
      child: AnimatedContainer(
        key: fieldKey,
        duration: Motion.of(context, Motion.quick),
        width: width,
        height: height,
        constraints: BoxConstraints(minWidth: minWidth, minHeight: minHeight),
        padding: padding,
        alignment: alignment,
        decoration: BoxDecoration(
          color: AppFormField.fill(context, enabled: enabled),
          borderRadius: borderRadius,
          border: Border.fromBorderSide(etchedRing ? side.copyWith(color: Colors.transparent) : side),
        ),
        child: child,
      ),
    );
  }
}

/// Clickable sunken form field trigger shared by selectors and pickers.
class AppFieldButton extends StatefulWidget {
  const AppFieldButton({
    super.key,
    this.fieldKey,
    this.label,
    this.semanticsValue,
    this.text,
    this.hint,
    this.icon,
    this.open = false,
    this.error = false,
    this.width,
    required this.onPressed,
  });

  final Key? fieldKey;
  final String? label, semanticsValue, text, hint;
  final IconData? icon;
  final bool open, error;
  final double? width;
  final VoidCallback? onPressed;

  @override
  State<AppFieldButton> createState() => _AppFieldButtonState();
}

class _AppFieldButtonState extends State<AppFieldButton> {
  var _hovered = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    final foreground = enabled ? scheme.onSurfaceVariant : BrandPalette.of(context).textMuted;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      value: widget.semanticsValue ?? widget.text,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        onFocusChange: (v) => setState(() => _focused = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.arrowDown): ActivateIntent(),
        },
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onPressed?.call())},
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AppFieldSurface(
            fieldKey: widget.fieldKey,
            enabled: enabled,
            focused: _focused || widget.open,
            error: widget.error,
            hovered: _hovered,
            width: widget.width,
            child: Row(
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 16, color: foreground),
                  const SizedBox(width: Space.sm),
                ],
                Expanded(
                  child: Text(
                    widget.text ?? widget.hint ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: widget.text == null || !enabled ? foreground : scheme.onSurface),
                  ),
                ),
                AnimatedRotation(
                  turns: widget.open ? .5 : 0,
                  duration: Motion.of(context, Motion.normal),
                  child: Icon(AppIcons.keyboard_arrow_down_rounded, size: 18, color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
