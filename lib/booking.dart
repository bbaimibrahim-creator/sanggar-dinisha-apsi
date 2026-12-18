enum StatusPesanan { sudahDibooking, disewa, selesai, dibatalkan }

enum StatusKostum { tersedia, disewa, dalamPencucian }

class Pesanan {
  Pesanan({
    required this.id,
    required this.idKostum,
    required this.namaPelanggan,
    required this.kontak,
    required this.tanggalSewa,
    required this.tanggalKembali,
    required this.dibuatPada,
    required this.total,
    this.status = StatusPesanan.sudahDibooking,
    this.dpDibayar,
    this.dpDiverifikasiPada,
    this.jumlahPelunasan,
    this.tanggalPelunasan,
    this.lunas = false,
    this.jumlah = 1,
    this.selesaiPada,
    this.dibatalkanPada,
    this.alasanBatal,
  });

  final String id;
  final String idKostum;
  final String namaPelanggan;
  final String kontak;
  final DateTime tanggalSewa;
  final DateTime tanggalKembali;
  final DateTime dibuatPada;
  final double total;
  StatusPesanan status;
  double? dpDibayar;
  DateTime? dpDiverifikasiPada;
  double? jumlahPelunasan;
  DateTime? tanggalPelunasan;
  bool lunas;
  final int jumlah;
  DateTime? selesaiPada;
  DateTime? dibatalkanPada;
  String? alasanBatal;

  double get sisaPembayaran {
    final sudah = (dpDibayar ?? 0) + (jumlahPelunasan ?? 0);
    final sisa = total - sudah;
    return sisa < 0 ? 0 : sisa;
  }
}

double hitungDPMinimum(double total) => total * 0.30;

bool verifikasiDP(Pesanan pesanan, double jumlahDP, DateTime waktu) {
  if (jumlahDP + 0.01 < hitungDPMinimum(pesanan.total)) return false;
  pesanan.dpDibayar = jumlahDP;
  pesanan.dpDiverifikasiPada = waktu;
  pesanan.status = StatusPesanan.disewa;
  return true;
}

bool catatPelunasan(Pesanan pesanan, double jumlah, DateTime waktu) {
  if (pesanan.status != StatusPesanan.disewa) return false;
  if (jumlah + 0.01 < pesanan.sisaPembayaran) return false;
  pesanan.jumlahPelunasan = jumlah;
  pesanan.tanggalPelunasan = waktu;
  pesanan.lunas = true;
  return true;
}

StatusKostum? statusKostumDariTeks(String? teks) {
  switch (teks) {
    case 'tersedia':
      return StatusKostum.tersedia;
    case 'disewa':
      return StatusKostum.disewa;
    case 'dalam pencucian':
      return StatusKostum.dalamPencucian;
    default:
      return null;
  }
}

String teksStatusKostum(StatusKostum status) {
  switch (status) {
    case StatusKostum.tersedia:
      return 'tersedia';
    case StatusKostum.disewa:
      return 'disewa';
    case StatusKostum.dalamPencucian:
      return 'dalam pencucian';
  }
}

String formatTanggalPendek(DateTime tanggal) =>
    '${tanggal.day}/${tanggal.month}/${tanggal.year}';

String teksStatusPesanan(Pesanan pesanan) {
  if (pesanan.status == StatusPesanan.dibatalkan) return 'Dibatalkan';
  if (pesanan.status == StatusPesanan.selesai) return 'Selesai';
  if (pesanan.lunas) return 'Lunas';
  return pesanan.status == StatusPesanan.disewa ? 'Disewa' : 'Sudah di-booking';
}

bool bolehHapusKostum(int jumlahPesanan) => jumlahPesanan == 0;

bool cocokCariPesanan(Pesanan pesanan, String kataKunci) {
  final kunci = kataKunci.trim().toLowerCase();
  if (kunci.isEmpty) return true;
  if (pesanan.namaPelanggan.toLowerCase().contains(kunci)) return true;
  if (pesanan.kontak.toLowerCase().contains(kunci)) return true;
  if (formatTanggalPendek(pesanan.tanggalSewa).contains(kunci)) return true;
  if (formatTanggalPendek(pesanan.tanggalKembali).contains(kunci)) return true;
  return false;
}

bool cekKetersediaan(DateTime tanggal, List<Pesanan> pesanan) {
  for (final p in pesanan) {
    if (!tanggal.isBefore(p.tanggalSewa) && !tanggal.isAfter(p.tanggalKembali)) {
      return false;
    }
  }
  return true;
}

int lamaSewaHari(DateTime mulai, DateTime kembali) {
  final hari = DateTime(kembali.year, kembali.month, kembali.day)
      .difference(DateTime(mulai.year, mulai.month, mulai.day))
      .inDays;
  return hari < 1 ? 1 : hari;
}

double hitungTotalSewa(
  num hargaPerHari,
  int jumlah,
  DateTime mulai,
  DateTime kembali,
) =>
    hargaPerHari.toDouble() * jumlah * lamaSewaHari(mulai, kembali);

bool rentangBentrok(
  DateTime mulaiA,
  DateTime selesaiA,
  DateTime mulaiB,
  DateTime selesaiB,
) =>
    !mulaiA.isAfter(selesaiB) && !selesaiA.isBefore(mulaiB);

int sisaStok(
  int stok,
  DateTime mulai,
  DateTime selesai,
  List<Pesanan> pesanan,
) {
  var terpakai = 0;
  for (final p in pesanan) {
    if (!pesananAktif(p)) continue;
    if (rentangBentrok(mulai, selesai, p.tanggalSewa, p.tanggalKembali)) {
      terpakai += p.jumlah;
    }
  }
  final sisa = stok - terpakai;
  return sisa < 0 ? 0 : sisa;
}

Map<String, int> ringkasanPenyewaan(List<Pesanan> pesanan) {
  final aktif = pesanan.where(pesananAktif).toList();
  return {
    'total': aktif.length,
    'menungguDP':
        aktif.where((p) => p.status == StatusPesanan.sudahDibooking).length,
    'disewa': aktif.where((p) => p.status == StatusPesanan.disewa).length,
    'lunas': aktif.where((p) => p.lunas).length,
  };
}

bool bolehDikembalikan(Pesanan p) => p.status == StatusPesanan.disewa && p.lunas;

bool pesananAktif(Pesanan p) =>
    p.status != StatusPesanan.selesai && p.status != StatusPesanan.dibatalkan;

bool bolehDibatalkan(Pesanan p, {required bool olehAdmin}) {
  if (!pesananAktif(p)) return false;
  if (olehAdmin) return true;
  return p.status == StatusPesanan.sudahDibooking && p.dpDibayar == null;
}

bool batalkanPesanan(
  Pesanan p,
  String alasan,
  DateTime waktu, {
  required bool olehAdmin,
}) {
  if (!bolehDibatalkan(p, olehAdmin: olehAdmin)) return false;
  p.status = StatusPesanan.dibatalkan;
  p.dibatalkanPada = waktu;
  p.alasanBatal = alasan;
  return true;
}

bool selesaikanPesanan(Pesanan p, DateTime waktu) {
  if (p.status != StatusPesanan.disewa) return false;
  p.status = StatusPesanan.selesai;
  p.selesaiPada = waktu;
  return true;
}

DateTime tanggalRiwayat(Pesanan p) => p.status == StatusPesanan.dibatalkan
    ? (p.dibatalkanPada ?? p.dibuatPada)
    : (p.selesaiPada ?? p.tanggalKembali);

List<Pesanan> filterRiwayat(
  List<Pesanan> pesanan,
  StatusPesanan status,
  DateTime? tanggal,
) {
  final hasil = pesanan.where((p) {
    if (p.status != status) return false;
    if (tanggal == null) return true;
    final t = tanggalRiwayat(p);
    return t.year == tanggal.year && t.month == tanggal.month && t.day == tanggal.day;
  }).toList();
  hasil.sort((a, b) => tanggalRiwayat(b).compareTo(tanggalRiwayat(a)));
  return hasil;
}
