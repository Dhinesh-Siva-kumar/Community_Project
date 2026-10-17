// Renders assets/images/logo.svg into the PNGs flutter_launcher_icons uses.
// Regenerate the app icon after changing the logo:
//   flutter test tool/render_launcher_icon_test.dart
//   dart run flutter_launcher_icons
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _render(WidgetTester tester, {required String out, required double logoFraction}) async {
  const size = 1024.0;
  final key = GlobalKey();
  // Real file I/O must run outside the test's fake async zone.
  final source = (await tester.runAsync(() => File('assets/images/logo.svg').readAsString()))!;
  // Tests have no real fonts, so draw the bold "T" as shapes instead of <text>.
  final svg = source.replaceFirst(
    RegExp(r'<text[^>]*>T</text>'),
    '<path fill="#F97316" d="M16.9 16.9h6.2v1.7h-2.25v5.6h-1.7v-5.6h-2.25z"/>',
  );
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: SvgPicture.string(svg, width: size * logoFraction, height: size * logoFraction),
            ),
          ),
        ),
      ),
    ),
  );
  // Let the SVG decode for real, then paint it.
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(out).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('render launcher icon PNGs', (tester) async {
    tester.view
      ..physicalSize = const Size(1024, 1024)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => Directory('assets/icon').create(recursive: true));
    // Full-bleed icon (iOS / legacy Android) and a padded adaptive foreground.
    await _render(tester, out: 'assets/icon/icon.png', logoFraction: 1);
    await _render(tester, out: 'assets/icon/icon_foreground.png', logoFraction: 0.62);
    expect(File('assets/icon/icon.png').existsSync(), isTrue);
  });
}
