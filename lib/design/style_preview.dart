import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'theme.dart';

extension InterfaceStyleName on InterfaceStyle {
  String label(AppLocalizations l) => switch (this) {
    InterfaceStyle.clear => l.styleNameClear,
    InterfaceStyle.cumulus => l.styleNameCumulus,
    InterfaceStyle.dew => l.styleNameDew,
  };
}

/// A miniature of the shell drawn in [style] with the current palette: a sidebar with its selected item,
/// a search field, a host card and a primary button.
class StylePreview extends StatelessWidget {
  const StylePreview(this.style, {super.key, this.height = 56});

  final InterfaceStyle style;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = BrandPalette.fromTheme(theme);
    final tokens = StyleTokens.build(style, p);
    Widget bar(Color color, double width, [double h = 3]) => Container(
      width: width,
      height: h,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(h / 2)),
    );
    final layered = style.layered;
    final glass = style.glass;
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 80 || constraints.maxHeight < 44;
        final railWidth = compact ? 16.0 : 22.0;
        final pad = compact ? 4.0 : 6.0;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: railWidth,
              color: p.sidebar,
              padding: EdgeInsets.symmetric(vertical: pad, horizontal: compact ? 2.5 : 4),
              child: Column(
                children: [
                  if (layered)
                    RaisedSurface(
                      width: compact ? 11 : 14,
                      height: compact ? 10 : 12,
                      radius: glass ? Radii.pill : 4,
                      alignment: Alignment.center,
                      child: bar(p.controlPrimary, compact ? 5 : 6, 2),
                    )
                  else
                    Container(
                      width: compact ? 11 : 14,
                      height: compact ? 10 : 12,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.navigationSelection, borderRadius: BorderRadius.circular(4)),
                      child: bar(p.onNavigationSelection, compact ? 5 : 6, 2),
                    ),
                  SizedBox(height: compact ? 3 : 5),
                  bar(p.textSecondary, compact ? 6 : 8, 2),
                  SizedBox(height: compact ? 3 : 5),
                  bar(p.textSecondary, compact ? 6 : 8, 2),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SunkenSurface(
                            height: compact ? 8 : 10,
                            radius: glass ? Radii.pill : 3,
                            fill: layered ? null : p.surface,
                          ),
                        ),
                        SizedBox(width: compact ? 3 : 4),
                        if (layered)
                          RaisedSurface.accent(
                            p.fillPrimary,
                            width: compact ? 12 : 16,
                            height: compact ? 8 : 10,
                            radius: glass ? Radii.pill : 3,
                          )
                        else
                          Container(
                            width: compact ? 12 : 16,
                            height: compact ? 8 : 10,
                            decoration: BoxDecoration(color: p.fillPrimary, borderRadius: BorderRadius.circular(3)),
                          ),
                      ],
                    ),
                    SizedBox(height: compact ? 3 : 5),
                    Expanded(
                      child: RaisedSurface(
                        radius: glass ? 9 : 4,
                        padding: EdgeInsets.symmetric(horizontal: compact ? 3.5 : 5),
                        child: Row(
                          children: [
                            Container(
                              width: compact ? 7 : 9,
                              height: compact ? 7 : 9,
                              decoration: BoxDecoration(
                                color: p.primary.withValues(alpha: layered ? .22 : .14),
                                borderRadius: BorderRadius.circular(glass ? 4.5 : 2.5),
                              ),
                            ),
                            SizedBox(width: compact ? 3.5 : 5),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FractionallySizedBox(widthFactor: .82, child: bar(p.text, double.infinity, compact ? 2.5 : 3)),
                                  SizedBox(height: compact ? 2 : 3),
                                  FractionallySizedBox(widthFactor: .54, child: bar(p.textSecondary, double.infinity, compact ? 2.5 : 3)),
                                ],
                              ),
                            ),
                          ],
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
    return Theme(
      data: theme.copyWith(extensions: [...theme.extensions.values.where((e) => e is! StyleTokens), tokens]),
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: tokens.canvas,
          borderRadius: BorderRadius.circular(Radii.control - 2),
          border: Border.all(color: p.borderSubtle),
        ),
        child: content,
      ),
    );
  }
}
