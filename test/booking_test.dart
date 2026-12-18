import 'package:flutter_test/flutter_test.dart';
import 'package:sanggar_dinisha_firebase/booking.dart';

void main() {
  test('DP minimum adalah 30 persen dari total sewa', () {
    expect(hitungDPMinimum(1000000), 300000);
  });

  test('DP di bawah minimum tidak mengubah status booking', () {
    final pesanan = Pesanan(
      id: 'P-001',
      idKostum: 'K-001',
      namaPelanggan: 'Siti',
      kontak: '08123',
      tanggalSewa: DateTime(2026, 12, 1),
      tanggalKembali: DateTime(2026, 12, 4),
      dibuatPada: DateTime(2026, 11, 20),
      total: 500000,
    );

    final berubah = verifikasiDP(pesanan, 100000, DateTime(2026, 11, 21));

    expect(berubah, isFalse);
    expect(pesanan.status, StatusPesanan.sudahDibooking);
  });

  test('DP minimal diterima mengubah status menjadi disewa', () {
    final pesanan = Pesanan(
      id: 'P-002',
      idKostum: 'K-001',
      namaPelanggan: 'Rina',
      kontak: '08124',
      tanggalSewa: DateTime(2026, 12, 1),
      tanggalKembali: DateTime(2026, 12, 4),
      dibuatPada: DateTime(2026, 11, 20),
      total: 500000,
    );

    final berubah = verifikasiDP(pesanan, 150000, DateTime(2026, 11, 21));

    expect(berubah, isTrue);
    expect(pesanan.status, StatusPesanan.disewa);
  });

  test('booking lama tetap menghalangi ketersediaan', () {
    final pesanan = Pesanan(
      id: 'P-003',
      idKostum: 'K-001',
      namaPelanggan: 'Ani',
      kontak: '08125',
      tanggalSewa: DateTime(2026, 12, 1),
      tanggalKembali: DateTime(2026, 12, 4),
      dibuatPada: DateTime(2026, 11, 1),
      total: 500000,
    );

    final tersedia = cekKetersediaan(DateTime(2026, 12, 2), [pesanan]);

    expect(tersedia, isFalse);
  });

  test('pelunasan hanya sah setelah DP diverifikasi dan lunas saat dibayar penuh', () {
    final pesanan = Pesanan(
      id: 'P-004',
      idKostum: 'K-001',
      namaPelanggan: 'Budi',
      kontak: '08126',
      tanggalSewa: DateTime(2026, 12, 1),
      tanggalKembali: DateTime(2026, 12, 4),
      dibuatPada: DateTime(2026, 11, 20),
      total: 500000,
      status: StatusPesanan.disewa,
      dpDibayar: 150000,
    );

    final berhasil = catatPelunasan(pesanan, 350000, DateTime(2026, 11, 30));

    expect(berhasil, isTrue);
    expect(pesanan.lunas, isTrue);
    expect(pesanan.sisaPembayaran, 0);
  });

  test('pelunasan ditolak sebelum DP diverifikasi', () {
    final pesanan = Pesanan(
      id: 'P-005',
      idKostum: 'K-001',
      namaPelanggan: 'Sari',
      kontak: '08127',
      tanggalSewa: DateTime(2026, 12, 1),
      tanggalKembali: DateTime(2026, 12, 4),
      dibuatPada: DateTime(2026, 11, 20),
      total: 500000,
    );

    final berhasil = catatPelunasan(pesanan, 350000, DateTime(2026, 11, 30));

    expect(berhasil, isFalse);
    expect(pesanan.lunas, isFalse);
  });

  test('status kostum hanya tersedia, disewa, atau dalam pencucian', () {
    final status = statusKostumDariTeks('dalam pencucian');

    expect(status, StatusKostum.dalamPencucian);
    expect(statusKostumDariTeks('tidak jelas'), isNull);
  });

  test('pencarian pesanan mencocokkan nama atau tanggal', () {
    final pesanan = Pesanan(
      id: 'P-006',
      idKostum: 'K-001',
      namaPelanggan: 'Rina Wati',
      kontak: '08124',
      tanggalSewa: DateTime(2026, 12, 14),
      tanggalKembali: DateTime(2026, 12, 17),
      dibuatPada: DateTime(2026, 11, 20),
      total: 500000,
    );

    expect(cocokCariPesanan(pesanan, 'rina'), isTrue);
    expect(cocokCariPesanan(pesanan, '14/12/2026'), isTrue);
    expect(cocokCariPesanan(pesanan, 'budi'), isFalse);
  });

  test('ringkasan menghitung pesanan menunggu DP, disewa, dan lunas', () {
    final a = Pesanan(
      id: 'A',
      idKostum: 'K',
      namaPelanggan: 'A',
      kontak: '1',
      tanggalSewa: DateTime(2026, 12, 1),
      tanggalKembali: DateTime(2026, 12, 2),
      dibuatPada: DateTime(2026, 11, 1),
      total: 100000,
    );
    final b = Pesanan(
      id: 'B',
      idKostum: 'K',
      namaPelanggan: 'B',
      kontak: '2',
      tanggalSewa: DateTime(2026, 12, 3),
      tanggalKembali: DateTime(2026, 12, 4),
      dibuatPada: DateTime(2026, 11, 1),
      total: 200000,
    );
    verifikasiDP(b, 60000, DateTime(2026, 11, 2));
    catatPelunasan(b, 140000, DateTime(2026, 12, 3));

    final ringkasan = ringkasanPenyewaan([a, b]);

    expect(ringkasan['total'], 2);
    expect(ringkasan['menungguDP'], 1);
    expect(ringkasan['disewa'], 1);
    expect(ringkasan['lunas'], 1);
  });

  test('teks status pesanan mengikuti status dan pelunasan', () {
    final p = Pesanan(
      id: 'P',
      idKostum: 'K',
      namaPelanggan: 'Siti',
      kontak: '0812',
      tanggalSewa: DateTime(2026, 12, 1),
      tanggalKembali: DateTime(2026, 12, 4),
      dibuatPada: DateTime(2026, 11, 1),
      total: 100000,
    );

    expect(teksStatusPesanan(p), 'Sudah di-booking');
    verifikasiDP(p, 30000, DateTime(2026, 11, 2));
    expect(teksStatusPesanan(p), 'Disewa');
    catatPelunasan(p, 70000, DateTime(2026, 12, 1));
    expect(teksStatusPesanan(p), 'Lunas');
  });

  test('kostum tidak bisa dihapus saat masih ada pesanan', () {
    expect(bolehHapusKostum(0), isTrue);
    expect(bolehHapusKostum(1), isFalse);
  });

  test('sisa stok dikurangi jumlah kostum pada pesanan yang tanggalnya bentrok', () {
    Pesanan buat(String id, DateTime sewa, int jumlah) => Pesanan(
          id: id,
          idKostum: 'K-001',
          namaPelanggan: 'Ani',
          kontak: '08125',
          tanggalSewa: sewa,
          tanggalKembali: sewa.add(const Duration(days: 3)),
          dibuatPada: DateTime(2026, 11, 1),
          total: 500000,
          jumlah: jumlah,
        );
    final pesanan = [
      buat('P-1', DateTime(2026, 12, 1), 2),
      buat('P-2', DateTime(2026, 12, 10), 1),
    ];

    expect(sisaStok(5, DateTime(2026, 12, 3), DateTime(2026, 12, 6), pesanan), 3);
    expect(sisaStok(5, DateTime(2026, 12, 20), DateTime(2026, 12, 23), pesanan), 5);
    expect(sisaStok(2, DateTime(2026, 12, 4), DateTime(2026, 12, 10), pesanan), 0);
  });

  test('pesanan lama tanpa jumlah dihitung satu kostum', () {
    final pesanan = Pesanan(
      id: 'P-9',
      idKostum: 'K-001',
      namaPelanggan: 'Ani',
      kontak: '08125',
      tanggalSewa: DateTime(2026, 12, 1),
      tanggalKembali: DateTime(2026, 12, 4),
      dibuatPada: DateTime(2026, 11, 1),
      total: 500000,
    );
    expect(pesanan.jumlah, 1);
    expect(sisaStok(3, DateTime(2026, 12, 2), DateTime(2026, 12, 5), [pesanan]), 2);
  });

  Pesanan contoh(String id, {int hari = 1}) => Pesanan(
        id: id,
        idKostum: 'K-001',
        namaPelanggan: 'Ani',
        kontak: '08125',
        tanggalSewa: DateTime(2026, 12, hari),
        tanggalKembali: DateTime(2026, 12, hari + 3),
        dibuatPada: DateTime(2026, 11, 1),
        total: 300000,
      );

  test('pelanggan hanya bisa membatalkan sebelum DP diverifikasi', () {
    final p = contoh('P-1');
    expect(bolehDibatalkan(p, olehAdmin: false), isTrue);
    verifikasiDP(p, 90000, DateTime(2026, 11, 2));
    expect(bolehDibatalkan(p, olehAdmin: false), isFalse);
    expect(batalkanPesanan(p, 'batal', DateTime(2026, 11, 3), olehAdmin: true), isTrue);
    expect(p.status, StatusPesanan.dibatalkan);
    expect(teksStatusPesanan(p), 'Dibatalkan');
    expect(bolehDibatalkan(p, olehAdmin: true), isFalse);
  });

  test('pesanan dibatalkan atau selesai tidak mengurangi stok', () {
    final batal = contoh('P-1');
    batalkanPesanan(batal, '', DateTime(2026, 11, 2), olehAdmin: false);
    final selesai = contoh('P-2');
    verifikasiDP(selesai, 90000, DateTime(2026, 11, 2));
    expect(selesaikanPesanan(selesai, DateTime(2026, 12, 4)), isTrue);
    final aktif = contoh('P-3');
    expect(sisaStok(3, DateTime(2026, 12, 2), DateTime(2026, 12, 5),
        [batal, selesai, aktif]), 2);
  });

  test('riwayat difilter per status dan tanggal', () {
    final a = contoh('P-1');
    batalkanPesanan(a, '', DateTime(2026, 12, 2, 10), olehAdmin: true);
    final b = contoh('P-2');
    verifikasiDP(b, 90000, DateTime(2026, 11, 2));
    selesaikanPesanan(b, DateTime(2026, 12, 2, 15));
    final semua = [a, b, contoh('P-3')];
    expect(filterRiwayat(semua, StatusPesanan.dibatalkan, DateTime(2026, 12, 2))
        .map((p) => p.id), ['P-1']);
    expect(filterRiwayat(semua, StatusPesanan.selesai, DateTime(2026, 12, 3)), isEmpty);
    expect(filterRiwayat(semua, StatusPesanan.selesai, null).map((p) => p.id), ['P-2']);
  });

  test('ringkasan beranda tidak menghitung pesanan selesai atau dibatalkan', () {
    final selesai = contoh('P-1');
    verifikasiDP(selesai, 90000, DateTime(2026, 11, 2));
    catatPelunasan(selesai, 210000, DateTime(2026, 12, 1));
    selesaikanPesanan(selesai, DateTime(2026, 12, 4));
    final batal = contoh('P-2');
    batalkanPesanan(batal, '', DateTime(2026, 11, 3), olehAdmin: true);
    final disewa = contoh('P-3');
    verifikasiDP(disewa, 90000, DateTime(2026, 11, 2));

    final r = ringkasanPenyewaan([selesai, batal, disewa, contoh('P-4')]);

    expect(r['total'], 2);
    expect(r['menungguDP'], 1);
    expect(r['disewa'], 1);
    expect(r['lunas'], 0);
  });

  test('pengembalian hanya boleh setelah pesanan disewa dan lunas', () {
    final p = contoh('P-1');
    expect(bolehDikembalikan(p), isFalse);
    verifikasiDP(p, 90000, DateTime(2026, 11, 2));
    expect(bolehDikembalikan(p), isFalse);
    catatPelunasan(p, 210000, DateTime(2026, 12, 1));
    expect(bolehDikembalikan(p), isTrue);
    selesaikanPesanan(p, DateTime(2026, 12, 4));
    expect(bolehDikembalikan(p), isFalse);
  });
}
