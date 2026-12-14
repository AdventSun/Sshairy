import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sshairy/design/dialog.dart';
import 'package:sshairy/design/popup.dart';
import 'package:sshairy/design/style_preview.dart';
import 'package:sshairy/design/theme.dart';
import 'package:sshairy/features/settings/api.dart';
import 'package:sshairy/features/settings/application/style_intro.dart';
import 'package:sshairy/features/settings/presentation/style_intro.dart';
import 'package:sshairy/foundation/data_dir.dart';
import 'package:sshairy/l10n/app_localizations.dart';

class _MemoryIntroStore implements StyleIntroStore {
  var shown = false;

  @override
  bool load() => shown;

  @override
  Future<void> markShown() async => shown = true;
}

/// Interface styles (docs/UI.md §2, §5): the setting, icon swap, layered/glass tokens and the one-time 3-style intro.
void main() {
  tearDown(() => AppIcons.style = InterfaceStyle.clear);

  group('setting', () {
    test('defaults to Clear and round-trips Cumulus and Dew', () {
      expect(const Settings().interfaceStyle, InterfaceStyle.clear);
      for (final style in [InterfaceStyle.cumulus, InterfaceStyle.dew]) {
        final settings = Settings.fromJson({'interfaceStyle': style.name});
        expect(settings.interfaceStyle, style);
        expect(settings.toJson()['interfaceStyle'], style.name);
      }
    });

    test('a style from a newer build reads as Clear and is kept verbatim', () {
      final settings = Settings.fromJson({'interfaceStyle': 'nimbus'});
      expect(settings.interfaceStyle, InterfaceStyle.clear);
      expect(settings.toJson()['interfaceStyle'], 'nimbus');
    });
  });

  group('icons', () {
    test('mapped icons swap to Lucide in Cumulus and Dew, and back', () {
      expect(AppIcons.close.fontFamily, 'MaterialIcons');
      expect(AppIcons.close, Icons.close);
      for (final style in [InterfaceStyle.cumulus, InterfaceStyle.dew]) {
        AppIcons.style = style;
        expect(AppIcons.close.fontFamily, 'Lucide');
        expect(AppIcons.close.codePoint, isNot(Icons.close.codePoint));
        expect(AppIcons.arrow_back.matchTextDirection, isTrue);
      }
      AppIcons.style = InterfaceStyle.clear;
      expect(AppIcons.close, Icons.close);
    });

    test('glyphs without a Lucide counterpart keep Material', () {
      for (final style in [InterfaceStyle.cumulus, InterfaceStyle.dew]) {
        AppIcons.style = style;
        expect(AppIcons.circle, Icons.circle);
        expect(AppIcons.radio_button_checked, Icons.radio_button_checked);
      }
    });
  });

  group('tokens', () {
    test('Clear is flat, Cumulus is opaque layered, and Dew is translucent glass with readable contrast', () {
      for (final accent in Accent.values) {
        for (final brightness in Brightness.values) {
          final palette = accent.palette(brightness);
          final clear = buildTheme(brightness, accent).extension<StyleTokens>()!;
          final cumulus = buildTheme(
            brightness,
            accent,
            AppFonts.uiSize,
            null,
            null,
            InterfaceStyle.cumulus,
          ).extension<StyleTokens>()!;
          final glass = buildTheme(
            brightness,
            accent,
            AppFonts.uiSize,
            null,
            null,
            InterfaceStyle.dew,
          ).extension<StyleTokens>()!;
          expect(clear.layered, isFalse);
          expect(clear.glass, isFalse);
          expect(clear.shadows(), isEmpty);
          expect(cumulus.layered, isTrue);
          expect(cumulus.glass, isFalse);
          expect(cumulus.shadows(), hasLength(2));
          // The canvas sits a touch deeper than the cards so they read as raised.
          expect(cumulus.canvas.computeLuminance(), lessThanOrEqualTo(cumulus.raisedFill.first.computeLuminance()));
          expect(glass.layered, isTrue);
          expect(glass.glass, isTrue);
          expect(glass.canvas, palette.background);
          expect(glass.shadows(), hasLength(2));
          expect(glass.raisedFill.every((c) => c.a < 1), isTrue);
          expect(glass.popupFill.every((c) => c.a < 1), isTrue);
          expect(glass.glassMeniscus.a, greaterThan(0));
          if (brightness == Brightness.light) {
            expect(glass.glassMeniscus.computeLuminance(), lessThan(glass.raisedFill.first.computeLuminance()));
          }
          expect(glass.glassRadius(Radii.control), Radii.pill);
          expect(glass.glassRadius(Radii.card), greaterThan(Radii.card));
          // Primary text stays readable (>= 4.5:1) over blended Dew glass cards and popups in every theme.
          for (final surface in [...glass.raisedFill, ...glass.popupFill]) {
            final effective = Color.alphaBlend(surface, glass.canvas);
            expect(colorContrast(palette.text, effective), greaterThanOrEqualTo(4.5));
          }
        }
      }
    });

    final layeredVariant = ValueVariant<(InterfaceStyle, Brightness)>({
      for (final s in [InterfaceStyle.cumulus, InterfaceStyle.dew])
        for (final b in Brightness.values) (s, b),
    });
    testWidgets('list hover and selection stay distinct without shadow or layout shift', (tester) async {
      final (activeStyle, activeBrightness) = layeredVariant.currentValue!;
      Future<void> show(InterfaceStyle style, {bool selected = false, bool enabled = true}) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(activeBrightness, Accent.blue, AppFonts.uiSize, null, null, style),
            home: Center(
              child: PopupRow(selected: selected, onTap: enabled ? () {} : null, child: const Text('Folder')),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final bevel = find.byType(RaisedSurface);
      await show(activeStyle);
      final label = find.text('Folder');
      final bounds = tester.getRect(label);
      expect(bevel, findsNothing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(bounds.center);
      await tester.pumpAndSettle();
      final hovered = tester.widget<RaisedSurface>(bevel);
      expect(hovered.shadows, isEmpty);
      final visibleTint = contains(isA<Color>().having((color) => color.a, 'alpha', greaterThan(0)));
      expect(hovered.fill, visibleTint);
      if (activeStyle.glass) {
        expect(hovered.ring, visibleTint);
      } else {
        expect(hovered.ring, everyElement(Colors.transparent));
      }
      expect(tester.getRect(label), bounds);
      await show(activeStyle, selected: true);
      final selectedHovered = tester.widget<RaisedSurface>(bevel);
      expect(selectedHovered.fill, visibleTint);
      expect(selectedHovered.fill, isNot(equals(hovered.fill)));
      expect(selectedHovered.ring, visibleTint);
      expect(selectedHovered.shadows, isEmpty);
      expect(tester.getRect(label), bounds);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      final selected = tester.widget<RaisedSurface>(bevel);
      expect(selected.shadows, isEmpty);
      expect(selected.ring, visibleTint);
      expect(selected.fill, visibleTint);
      expect(selected.fill, isNot(equals(hovered.fill)));
      expect(selected.fill, isNot(equals(selectedHovered.fill)));
      expect(tester.getRect(label), bounds);
      await show(activeStyle);
      expect(bevel, findsNothing);
      await show(activeStyle, enabled: false);
      await mouse.moveTo(bounds.center);
      await tester.pumpAndSettle();
      expect(bevel, findsNothing);
      await show(InterfaceStyle.clear, selected: true);
      expect(bevel, findsNothing);
      expect(tester.getRect(label), bounds);
    }, variant: layeredVariant);

    testWidgets('a raised surface is flat in Clear, bevelled in Cumulus, and translucent glass in Dew', (tester) async {
      Future<BoxDecoration> outer(InterfaceStyle style) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(Brightness.light, Accent.blue, AppFonts.uiSize, null, null, style),
            home: const Center(child: RaisedSurface(key: Key('s'), width: 80, height: 40)),
          ),
        );
        await tester.pumpAndSettle(); // MaterialApp animates between themes.
        final box = tester.widget<Container>(
          find.descendant(of: find.byKey(const Key('s')), matching: find.byType(Container)).first,
        );
        return box.decoration! as BoxDecoration;
      }

      final flat = await outer(InterfaceStyle.clear);
      expect(flat.border, isNotNull);
      expect(flat.boxShadow, isNull);
      final raised = await outer(InterfaceStyle.cumulus);
      expect(raised.gradient, isNull);
      expect(raised.color!.a, 1);
      expect(raised.boxShadow, hasLength(2));
      final glass = await outer(InterfaceStyle.dew);
      expect(glass.gradient, isNull);
      expect(glass.color!.a, inExclusiveRange(0, 1));
      expect(glass.boxShadow, isNull);
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: find.byKey(const Key('s')), matching: find.byType(CustomPaint)).first,
      );
      expect((paint.foregroundPainter! as GlassRimPainter).outerShadows, hasLength(2));
    });

    testWidgets('PopupSurface applies BackdropFilter only in Dew', (tester) async {
      Future<void> show(InterfaceStyle style) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(Brightness.dark, Accent.blue, AppFonts.uiSize, null, null, style),
            home: const Center(child: PopupSurface(child: SizedBox(width: 120, height: 60))),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(InterfaceStyle.clear);
      expect(find.byType(BackdropFilter), findsNothing);
      await show(InterfaceStyle.cumulus);
      expect(find.byType(BackdropFilter), findsNothing);
      await show(InterfaceStyle.dew);
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('large Windows glass dialogs skip backdrop capture, small dialogs stay frosted', (tester) async {
      for (final width in [WorkspaceSize.settingsDialog, 400.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(
              Brightness.light,
              Accent.blue,
              AppFonts.uiSize,
              null,
              null,
              InterfaceStyle.dew,
            ).copyWith(platform: TargetPlatform.windows),
            home: Scaffold(
              body: AppDialog(width: width, content: const Text('Demo')),
            ),
          ),
        );
        expect(tester.widget<BackdropFilter>(find.byType(BackdropFilter)).enabled, width == 400);
      }
    });

    testWidgets('a live terminal keeps its subtree without a raster snapshot', (tester) async {
      await tester.pumpWidget(const MotionSnapshot(rasterize: false, freezeLayout: true, child: SizedBox.expand()));
      expect(find.byType(SnapshotWidget), findsNothing);
      expect(find.descendant(of: find.byType(MotionSnapshot), matching: find.byType(RepaintBoundary)), findsOneWidget);
    });

    testWidgets('StylePreview renders Dew with capsule controls and localized labels', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light, Accent.blue, AppFonts.uiSize, null, null, InterfaceStyle.dew),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final l = AppLocalizations.of(context);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(InterfaceStyle.dew.label(l)),
                    const SizedBox(width: 120, child: StylePreview(InterfaceStyle.dew)),
                  ],
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('凝露'), findsOneWidget);
      expect(
        tester.widgetList<CustomPaint>(find.byType(CustomPaint)).any((p) => p.foregroundPainter is GlassRimPainter),
        isTrue,
      );
    });
  });

  group('intro', () {
    late Directory dir;
    late _MemoryIntroStore store;
    late ProviderContainer container;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('sshairy-style-');
      store = _MemoryIntroStore();
      container = ProviderContainer(
        overrides: [dataDirProvider.overrideWithValue(dir.path), styleIntroStoreProvider.overrideWithValue(store)],
      );
      // Outside any widget test's fake clock, so the settings file's futures settle in tearDown.
      container.read(settingsProvider);
    });

    tearDown(() async {
      await container.read(settingsProvider.notifier).saved;
      container.dispose();
      dir.deleteSync(recursive: true);
    });

    test('appears at once, or as soon as nothing is in the way', () {
      final intro = container.read(styleIntroProvider.notifier);
      intro.offer(canShow: false);
      expect(container.read(styleIntroProvider).visible, isFalse);
      intro.offer(canShow: true);
      expect(container.read(styleIntroProvider).visible, isTrue);
      expect(store.shown, isFalse);
    });

    test('selecting styles switches live while keeping the card open until dismissed', () async {
      final intro = container.read(styleIntroProvider.notifier);
      intro.offer(canShow: true);
      await intro.select(InterfaceStyle.cumulus);
      expect(container.read(settingsProvider).interfaceStyle, InterfaceStyle.cumulus);
      expect(container.read(styleIntroProvider).visible, isTrue);
      await intro.select(InterfaceStyle.dew);
      expect(container.read(settingsProvider).interfaceStyle, InterfaceStyle.dew);
      expect(container.read(styleIntroProvider).visible, isTrue);
      await intro.select(InterfaceStyle.clear);
      expect(container.read(settingsProvider).interfaceStyle, InterfaceStyle.clear);
      await intro.select(InterfaceStyle.dew);
      await intro.dismiss();
      expect(container.read(settingsProvider).interfaceStyle, InterfaceStyle.dew);
      expect(container.read(styleIntroProvider).answered, isTrue);
      expect(container.read(styleIntroProvider).visible, isFalse);
      expect(store.shown, isTrue);
      intro.offer(canShow: true);
      expect(container.read(styleIntroProvider).visible, isFalse);
    });

    test('someone on Cumulus still sees the updated intro, while someone already on Dew does not', () async {
      await container.read(settingsProvider.notifier).set(SettingKeys.interfaceStyle, InterfaceStyle.cumulus);
      container.read(styleIntroProvider.notifier).offer(canShow: true);
      expect(container.read(styleIntroProvider).visible, isTrue);

      await container.read(settingsProvider.notifier).set(SettingKeys.interfaceStyle, InterfaceStyle.dew);
      final second = ProviderContainer(
        overrides: [
          dataDirProvider.overrideWithValue(dir.path),
          styleIntroStoreProvider.overrideWithValue(_MemoryIntroStore()),
        ],
      );
      addTearDown(second.dispose);
      await second.read(settingsProvider.notifier).set(SettingKeys.interfaceStyle, InterfaceStyle.dew);
      second.read(styleIntroProvider.notifier).offer(canShow: true);
      expect(second.read(styleIntroProvider).visible, isFalse);
    });

    test('a legacy v1 style_intro.json file still triggers the v2 intro once, then persists v2', () async {
      final path = '${dir.path}/style_intro.json';
      File(path).writeAsStringSync('{"shown":true}');
      final fileStore = FileStyleIntroStore(path);
      expect(fileStore.load(), isFalse);
      await fileStore.markShown();
      expect(fileStore.load(), isTrue);
    });

    testWidgets('the host floats the card right after the first frame of the updated app', (tester) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const StyleIntroHost(child: SizedBox.expand()),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(StyleIntroCard), findsOneWidget);
    });

    testWidgets('the card lets the user switch between Clear, Cumulus and Dew live and confirm', (tester) async {
      final picked = <InterfaceStyle>[];
      var done = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 460,
                child: StyleIntroCard(selected: InterfaceStyle.clear, onSelect: picked.add, onDone: () => done++),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(StylePreview), findsNWidgets(3));
      expect(find.text('晴空'), findsOneWidget);
      expect(find.text('积云'), findsOneWidget);
      expect(find.text('凝露'), findsOneWidget);
      await tester.tap(find.text('积云'));
      await tester.tap(find.text('凝露'));
      await tester.tap(find.text('晴空'));
      await tester.tap(find.text('完成'));
      expect(picked, [InterfaceStyle.cumulus, InterfaceStyle.dew, InterfaceStyle.clear]);
      expect(done, 1);
    });
  });
}
