import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathmentor/core/theme.dart';
import 'package:mathmentor/widgets/icon_badge.dart';

Future<void> _pump(WidgetTester tester, Widget child, {bool light = false}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: light ? buildLightTheme() : buildDarkTheme(),
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  test('every syllabus unit has its own icon', () {
    final Set<IconData> icons = <IconData>{
      for (int unit = 1; unit <= 12; unit++) unitIcon(unit),
    };
    expect(icons, hasLength(12));
    expect(icons, isNot(contains(unitIcon(13))));
    expect(unitIcon(0), Icons.calculate_rounded);
  });

  test('stripEmoji drops emoji from server text, keeps maths and Urdu', () {
    expect(
      stripEmoji('Bilkul sahi! Bohat acha! ✅'),
      'Bilkul sahi! Bohat acha!',
    );
    expect(
      stripEmoji('Shabash! 3 sawaal lagataar sahi! 🔥'),
      'Shabash! 3 sawaal lagataar sahi!',
    );
    expect(stripEmoji('ہمت مت ہارو! 🌟'), 'ہمت مت ہارو!');
    expect(stripEmoji('√2 · π = 3.14'), '√2 · π = 3.14');
  });

  testWidgets('outlined badge paints the icon through a gradient', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      const IconBadge(icon: Icons.star_rounded, color: Colors.amber),
    );
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byIcon(Icons.star_rounded),
        matching: find.byType(ShaderMask),
      ),
      findsOneWidget,
    );
    expect(tester.getSize(find.byType(IconBadge)), const Size(44, 44));
  });

  testWidgets('filled badge uses the accent gradient and onAccent icon', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      const IconBadge(icon: Icons.school_rounded, filled: true, glow: false),
      light: true,
    );
    final Icon icon = tester.widget(find.byIcon(Icons.school_rounded));
    expect(icon.color, GlassPalette.light.onAccent);
    expect(
      find.ancestor(
        of: find.byIcon(Icons.school_rounded),
        matching: find.byType(ShaderMask),
      ),
      findsNothing,
    );
  });

  testWidgets('IconLabel shows icon and text in one colour', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      const IconLabel(
        icon: Icons.local_fire_department_rounded,
        label: 'Streak: 3',
        color: Colors.orange,
        textKey: ValueKey<String>('label'),
      ),
    );
    final Text text = tester.widget(
      find.byKey(const ValueKey<String>('label')),
    );
    expect(text.style?.color, Colors.orange);
    final Icon icon = tester.widget(
      find.byIcon(Icons.local_fire_department_rounded),
    );
    expect(icon.color, Colors.orange);
  });
}
