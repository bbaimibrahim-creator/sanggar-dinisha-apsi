import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'booking.dart';

const _warna = Color(0xFFE91E8C);

String _tgl(DateTime? d) => d == null ? '' : formatTanggalPendek(d);

DateTime _hari(DateTime d) => DateTime(d.year, d.month, d.day);

List<Pesanan> filterPeriodeLaporan(List<Pesanan> pesanan, DateTime? awal, DateTime? akhir) {
  final hasil = pesanan.where((p) {
    final t = _hari(p.tanggalSewa);
    if (awal != null && t.isBefore(_hari(awal))) return false;
    if (akhir != null && t.isAfter(_hari(akhir))) return false;
    return true;
  }).toList()
    ..sort((a, b) => b.dibuatPada.compareTo(a.dibuatPada));
  return hasil;
}

Map<String, num> ringkasanLaporan(List<Pesanan> pesanan) {
  int hitung(bool Function(Pesanan) f) => pesanan.where(f).length;
  final tidakBatal = pesanan.where((p) => p.status != StatusPesanan.dibatalkan);
  return {
    'jumlah': pesanan.length,
    'sudahDibooking': hitung((p) => teksStatusPesanan(p) == 'Sudah di-booking'),
    'disewa': hitung((p) => teksStatusPesanan(p) == 'Disewa'),
    'lunas': hitung((p) => teksStatusPesanan(p) == 'Lunas'),
    'selesai': hitung((p) => p.status == StatusPesanan.selesai),
    'dibatalkan': hitung((p) => p.status == StatusPesanan.dibatalkan),
    'nilai': tidakBatal.fold<double>(0, (s, p) => s + p.total),
    'uangMasuk': pesanan.fold<double>(
        0, (s, p) => s + (p.dpDibayar ?? 0) + (p.jumlahPelunasan ?? 0)),
  };
}

List<int> buatLaporanXlsx(
  List<Pesanan> pesanan,
  Map<String, String> namaKostum, {
  String periode = 'Semua pesanan',
  DateTime? dibuat,
}) {
  final excel = xl.Excel.createExcel();
  final bawaan = excel.getDefaultSheet() ?? 'Sheet1';
  excel.rename(bawaan, 'Pesanan');
  final tebal = xl.CellStyle(bold: true);

  xl.CellValue teks(String s) => xl.TextCellValue(s);
  xl.CellValue uang(num? n) => xl.IntCellValue((n ?? 0).round());

  final daftar = excel['Pesanan'];
  const judul = [
    'No', 'ID Pesanan', 'Tanggal Pesan', 'Pelanggan', 'No. WhatsApp', 'Kostum', 'Jumlah',
    'Tanggal Sewa', 'Tanggal Kembali', 'Status', 'Total (Rp)', 'DP Dibayar (Rp)',
    'Pelunasan (Rp)', 'Sisa Bayar (Rp)', 'Tanggal Selesai', 'Tanggal Dibatalkan', 'Alasan Batal',
  ];
  daftar.appendRow(judul.map(teks).toList());
  for (var i = 0; i < judul.length; i++) {
    daftar.cell(xl.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0)).cellStyle = tebal;
    daftar.setColumnWidth(i, i == 0 || i == 6 ? 6 : 18);
  }
  for (var i = 0; i < pesanan.length; i++) {
    final p = pesanan[i];
    daftar.appendRow([
      xl.IntCellValue(i + 1),
      teks(p.id),
      teks(_tgl(p.dibuatPada)),
      teks(p.namaPelanggan),
      teks(p.kontak),
      teks(namaKostum[p.idKostum] ?? p.idKostum),
      xl.IntCellValue(p.jumlah),
      teks(_tgl(p.tanggalSewa)),
      teks(_tgl(p.tanggalKembali)),
      teks(teksStatusPesanan(p)),
      uang(p.total),
      uang(p.dpDibayar),
      uang(p.jumlahPelunasan),
      uang(p.status == StatusPesanan.dibatalkan ? 0 : p.sisaPembayaran),
      teks(_tgl(p.selesaiPada)),
      teks(_tgl(p.dibatalkanPada)),
      teks(p.alasanBatal ?? ''),
    ]);
  }

  final r = ringkasanLaporan(pesanan);
  final ringkas = excel['Ringkasan'];
  final baris = <List<xl.CellValue>>[
    [teks('Laporan Pesanan Sanggar Dinisha')],
    [teks('Periode (tanggal sewa)'), teks(periode)],
    [teks('Dibuat pada'), teks(_tgl(dibuat ?? DateTime.now()))],
    [teks('')],
    [teks('Jumlah pesanan'), xl.IntCellValue(r['jumlah']!.toInt())],
    [teks('Sudah di-booking'), xl.IntCellValue(r['sudahDibooking']!.toInt())],
    [teks('Disewa (belum lunas)'), xl.IntCellValue(r['disewa']!.toInt())],
    [teks('Lunas (belum dikembalikan)'), xl.IntCellValue(r['lunas']!.toInt())],
    [teks('Selesai'), xl.IntCellValue(r['selesai']!.toInt())],
    [teks('Dibatalkan'), xl.IntCellValue(r['dibatalkan']!.toInt())],
    [teks('')],
    [teks('Total nilai pesanan, tanpa yang dibatalkan (Rp)'), uang(r['nilai'])],
    [teks('Uang masuk: DP + pelunasan (Rp)'), uang(r['uangMasuk'])],
  ];
  for (final b in baris) {
    ringkas.appendRow(b);
  }
  ringkas.cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).cellStyle = tebal;
  ringkas.setColumnWidth(0, 44);
  ringkas.setColumnWidth(1, 22);

  excel.setDefaultSheet('Pesanan');
  return excel.encode()!;
}

class HalamanLaporan extends StatefulWidget {
  const HalamanLaporan({super.key, required this.muatPesanan, required this.muatNamaKostum});

  final Future<List<Pesanan>> Function() muatPesanan;
  final Future<Map<String, String>> Function() muatNamaKostum;

  @override
  State<HalamanLaporan> createState() => _HalamanLaporanState();
}

class _HalamanLaporanState extends State<HalamanLaporan> {
  late Future<(List<Pesanan>, Map<String, String>)> _data = _muat();
  DateTime? _awal;
  DateTime? _akhir;
  bool _menyimpan = false;

  Future<(List<Pesanan>, Map<String, String>)> _muat() async {
    final hasil = await Future.wait([widget.muatPesanan(), widget.muatNamaKostum()])
        .timeout(const Duration(seconds: 20));
    return (hasil[0] as List<Pesanan>, hasil[1] as Map<String, String>);
  }

  String get _periode => _awal == null || _akhir == null
      ? 'Semua pesanan'
      : '${_tgl(_awal)} - ${_tgl(_akhir)}';

  void _pesan(String teks) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));

  Future<void> _pilihRentang() async {
    final sekarang = DateTime.now();
    final hasil = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(sekarang.year + 2, 12, 31),
      initialDateRange: _awal == null || _akhir == null
          ? DateTimeRange(start: DateTime(sekarang.year, sekarang.month), end: sekarang)
          : DateTimeRange(start: _awal!, end: _akhir!),
      helpText: 'Pilih periode tanggal sewa',
    );
    if (hasil == null) return;
    setState(() {
      _awal = hasil.start;
      _akhir = hasil.end;
    });
  }

  Future<void> _unduh(List<Pesanan> pesanan, Map<String, String> namaKostum) async {
    if (pesanan.isEmpty) {
      _pesan('Tidak ada pesanan pada periode ini');
      return;
    }
    setState(() => _menyimpan = true);
    try {
      final bytes = buatLaporanXlsx(pesanan, namaKostum, periode: _periode);
      final n = DateTime.now();
      final nama = 'Laporan_Pesanan_${n.year}-${n.month}-${n.day}_${n.hour}${n.minute}.xlsx';
      final uri = await FilePicker.saveFile(
        fileName: nama,
        bytes: Uint8List.fromList(bytes),
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        dialogTitle: 'Simpan laporan',
      );
      if (!mounted || uri == null) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 48),
          title: const Text('Laporan tersimpan'),
          content: Text(
            'File $nama sudah tersimpan di folder yang kamu pilih. Buka lewat aplikasi '
            'File/Download memakai Microsoft Excel, WPS Office, atau Google Sheets.',
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _warna),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) _pesan('Gagal membuat laporan: $e');
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  Widget _baris(String label, String nilai) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(nilai, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      );

  String _rp(num n) {
    final s = n.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return 'Rp $b';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Pesanan'),
        backgroundColor: _warna,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<(List<Pesanan>, Map<String, String>)>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Gagal memuat pesanan: ${snap.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: _warna),
                      onPressed: () => setState(() => _data = _muat()),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator(color: _warna));
          }
          final (semua, namaKostum) = snap.data!;
          final pesanan = filterPeriodeLaporan(semua, _awal, _akhir);
          final r = ringkasanLaporan(pesanan);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Periode (berdasarkan tanggal sewa)',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(_periode, style: const TextStyle(fontSize: 16, color: _warna)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _pilihRentang,
                            icon: const Icon(Icons.date_range),
                            label: const Text('Pilih tanggal'),
                          ),
                          if (_awal != null)
                            TextButton(
                              onPressed: () => setState(() => _awal = _akhir = null),
                              child: const Text('Semua pesanan'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _baris('Jumlah pesanan', '${r['jumlah']}'),
                      _baris('Sudah di-booking', '${r['sudahDibooking']}'),
                      _baris('Disewa (belum lunas)', '${r['disewa']}'),
                      _baris('Lunas (belum dikembalikan)', '${r['lunas']}'),
                      _baris('Selesai', '${r['selesai']}'),
                      _baris('Dibatalkan', '${r['dibatalkan']}'),
                      const Divider(),
                      _baris('Total nilai pesanan', _rp(r['nilai']!)),
                      _baris('Uang masuk (DP + pelunasan)', _rp(r['uangMasuk']!)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'File Excel berisi sheet "Pesanan" (detail tiap pesanan) dan "Ringkasan".',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _warna,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _menyimpan ? null : () => _unduh(pesanan, namaKostum),
                icon: const Icon(Icons.download),
                label: Text(_menyimpan ? 'Menyiapkan...' : 'Unduh Laporan (.xlsx)'),
              ),
            ],
          );
        },
      ),
    );
  }
}
