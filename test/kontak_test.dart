import 'package:flutter_test/flutter_test.dart';
import 'package:sanggar_dinisha_firebase/kontak.dart';

void main() {
  test('nomor WhatsApp diubah ke format 62', () {
    expect(nomorWaInternasional('0857-8228-0447'), '6285782280447');
    expect(nomorWaInternasional('6285782280447'), '6285782280447');
  });

  test('tautan WhatsApp membawa pesan yang di-encode', () {
    expect(tautanWhatsApp().toString(), 'https://wa.me/6285782280447');
    final uri = tautanWhatsApp('Halo kak\nNo. pesanan: A1');
    expect(uri.queryParameters['text'], 'Halo kak\nNo. pesanan: A1');
  });

  test('tautan Instagram', () {
    expect(tautanInstagram.toString(), 'https://instagram.com/sanggar_dinisha');
  });
}
