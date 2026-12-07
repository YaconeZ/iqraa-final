import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/widgets/page_insets.dart';

void main() {
  testWidgets('pagePadding deja sitio a la barra superior y a la de navegación', (tester) async {
    late EdgeInsets pad;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        extendBody: true,
        extendBodyBehindAppBar: true,
        appBar: AppBar(),
        bottomNavigationBar: const SizedBox(height: 90),
        body: Builder(builder: (c) {
          pad = pagePadding(c);
          return const SizedBox.expand();
        }),
      ),
    ));
    expect(pad.top, greaterThanOrEqualTo(kToolbarHeight));
    expect(pad.bottom, greaterThanOrEqualTo(90));
  });
}
