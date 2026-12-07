import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/widgets/iqra_logo.dart';

void main() {
  testWidgets('El logotipo se dibuja y anima sin errores en la barra superior', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(appBar: AppBar(centerTitle: true, toolbarHeight: 72, title: const IqraLogo())),
    ));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(IqraLogo), findsOneWidget);
    expect(find.bySemanticsLabel('Iqra'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Con "reducir animaciones" no hay animación en marcha', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: MaterialApp(home: Scaffold(body: Center(child: IqraLogo()))),
    ));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
