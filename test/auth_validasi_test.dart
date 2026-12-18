import 'package:flutter_test/flutter_test.dart';
import 'package:sanggar_dinisha_firebase/auth_validasi.dart';

void main() {
  test('konfirmasi kata sandi harus sama persis', () {
    expect(validasiKonfirmasi('rahasia123', 'rahasia123'), isNull);
    expect(validasiKonfirmasi('rahasia123', 'rahasia12'),
        'Kata sandi dan konfirmasi tidak sama');
  });

  test('kata sandi minimal enam karakter', () {
    expect(validasiPassword('12345'), 'Kata sandi minimal 6 karakter');
    expect(validasiPassword('123456'), isNull);
  });

  test('nomor telepon harus delapan sampai lima belas digit', () {
    expect(validasiKontak('0812-3456'), isNull);
    expect(validasiKontak('123'), 'Nomor telepon tidak valid');
  });

  test('error invalid credential diterjemahkan ke bahasa Indonesia', () {
    expect(pesanErrorAuth('invalid-credential'),
        'Email atau kata sandi salah. Periksa kembali.');
    expect(pesanErrorAuth('email-already-in-use'),
        'Email ini sudah terdaftar. Silakan masuk.');
  });

  test('portal admin memakai peran pemilik', () {
    expect(peranDariPortal('admin'), 'pemilik');
    expect(peranDariPortal('asisten'), 'asisten');
    expect(peranDariPortal('pelanggan'), 'pelanggan');
    expect(labelPortal('admin'), 'Admin');
  });

  test('login hanya boleh masuk ke portal sesuai peran akun', () {
    expect(portalSesuaiPeran('admin', 'pemilik'), isTrue);
    expect(portalSesuaiPeran('admin', 'asisten'), isFalse);
    expect(portalSesuaiPeran('asisten', 'asisten'), isTrue);
    expect(portalSesuaiPeran('pelanggan', 'pemilik'), isFalse);
  });

  test('kode akses staf wajib diisi saat daftar staf', () {
    expect(validasiKodeStaf(''), 'Kode akses staf wajib diisi');
    expect(validasiKodeStaf('DINISHA-STAF-2026'), isNull);
  });
}
