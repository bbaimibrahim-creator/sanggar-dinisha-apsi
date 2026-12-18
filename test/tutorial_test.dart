import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sanggar_dinisha_firebase/tutorial.dart';

void main() {
  testWidgets('tutorial bisa digeser sampai halaman terakhir lalu ditutup', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(onPressed: () => bukaTutorial(context), child: const Text('buka')),
        ),
      ),
    ));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    expect(find.text(daftarLangkahTutorial.first.judul), findsOneWidget);

    for (var i = 1; i < daftarLangkahTutorial.length; i++) {
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text(daftarLangkahTutorial[i].judul), findsOneWidget);
    }

    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.byType(HalamanTutorial), findsNothing);
  });
}
