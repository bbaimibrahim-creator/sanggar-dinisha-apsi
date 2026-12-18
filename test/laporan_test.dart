import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanggar_dinisha_firebase/booking.dart';
import 'package:sanggar_dinisha_firebase/laporan.dart';

Pesanan _p(String id, int hariSewa, int hariPesan) => Pesanan(
      id: id,
      idKostum: 'K-1',
      namaPelanggan: 'Ani',
      kontak: '08123456789',
      tanggalSewa: DateTime(2026, 12, hariSewa),
      tanggalKembali: DateTime(2026, 12, hariSewa + 3),
      dibuatPada: DateTime(2026, 11, hariPesan),
      total: 300000,
    );

void main() {
  test('filter periode memakai tanggal sewa dan mengurutkan dari pesanan terbaru', () {
    final semua = [_p('A', 1, 1), _p('B', 10, 5), _p('C', 20, 3)];
    expect(filterPeriodeLaporan(semua, null, null).map((p) => p.id), ['B', 'C', 'A']);
    expect(filterPeriodeLaporan(semua, DateTime(2026, 12, 5), DateTime(2026, 12, 20))
        .map((p) => p.id), ['B', 'C']);
  });

  test('ringkasan laporan menghitung status dan uang masuk', () {
    final a = _p('A', 1, 1);
    verifikasiDP(a, 90000, DateTime(2026, 11, 2));
    final b = _p('B', 2, 1);
    batalkanPesanan(b, '', DateTime(2026, 11, 3), olehAdmin: true);
    final r = ringkasanLaporan([a, b, _p('C', 3, 1)]);
    expect(r['jumlah'], 3);
    expect(r['disewa'], 1);
    expect(r['dibatalkan'], 1);
    expect(r['sudahDibooking'], 1);
    expect(r['nilai'], 600000);
    expect(r['uangMasuk'], 90000);
  });

  test('file xlsx berisi sheet Pesanan dan Ringkasan', () {
    final bytes = buatLaporanXlsx([_p('A', 1, 1)], {'K-1': 'Kebaya Bali'});
    final excel = Excel.decodeBytes(bytes);
    expect(excel.tables.keys, containsAll(['Pesanan', 'Ringkasan']));
    final baris = excel.tables['Pesanan']!.rows;
    expect(baris.length, 2);
    expect(baris[0][1]?.value.toString(), 'ID Pesanan');
    expect(baris[1][5]?.value.toString(), 'Kebaya Bali');
  });
}
