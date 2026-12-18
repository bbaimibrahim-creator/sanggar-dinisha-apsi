import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';


const _warna = Color(0xFFE91E8C);

const ketentuanSewaDefault = [
  'Harga sewa dihitung per hari. Pilih sendiri tanggal sewa dan tanggal kembali.',
  'DP minimal 30% dari total, diverifikasi oleh Pemilik.',
  'Kostum dikembalikan paling lambat H+1 setelah tanggal kembali; keterlambatan dikenai denda.',
  'Aksesoris yang rusak atau hilang diganti sesuai harga barang.',
];

DocumentReference<Map<String, dynamic>> get _dokKetentuan =>
    FirebaseFirestore.instance.collection('pengaturan').doc('ketentuanSewa');

List<String> rapikanKetentuan(String teks) =>
    teks.split('\n').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();

Future<List<String>> ambilKetentuanSewa() async {
  try {
    final d = await _dokKetentuan.get().timeout(const Duration(seconds: 10));
    final poin = (d.data()?['poin'] as List?)
        ?.whereType<String>()
        .where((t) => t.trim().isNotEmpty)
        .toList();
    if (poin != null && poin.isNotEmpty) return poin;
  } catch (_) {}
  return ketentuanSewaDefault;
}

Future<void> bukaUbahKetentuan(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HalamanUbahKetentuan()),
    );

class HalamanUbahKetentuan extends StatefulWidget {
  const HalamanUbahKetentuan({super.key});

  @override
  State<HalamanUbahKetentuan> createState() => _HalamanUbahKetentuanState();
}

class _HalamanUbahKetentuanState extends State<HalamanUbahKetentuan> {
  final _teks = TextEditingController();
  bool _memuat = true;
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    ambilKetentuanSewa().then((poin) {
      if (!mounted) return;
      setState(() {
        _teks.text = poin.join('\n');
        _memuat = false;
      });
    });
  }

  @override
  void dispose() {
    _teks.dispose();
    super.dispose();
  }

  void _pesan(String teks) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));

  Future<void> _simpan() async {
    final poin = rapikanKetentuan(_teks.text);
    if (poin.isEmpty) {
      _pesan('Isi minimal satu ketentuan');
      return;
    }
    setState(() => _menyimpan = true);
    try {
      await _dokKetentuan.set({
        'poin': poin,
        'diubahPada': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      _pesan('Ketentuan sewa disimpan');
      Navigator.pop(context);
    } catch (e) {
      final ditolak = e is FirebaseException && e.code == 'permission-denied';
      _pesan(ditolak
          ? 'Akses ditolak. Pastikan Firestore Rules terbaru sudah dipublish.'
          : 'Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pratinjau = rapikanKetentuan(_teks.text);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ubah Ketentuan Sewa'),
        backgroundColor: _warna,
        foregroundColor: Colors.white,
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator(color: _warna))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Tulis satu ketentuan per baris. Ketentuan ini tampil di halaman detail '
                  'kostum yang dilihat pelanggan.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _teks,
                  minLines: 8,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'Ketentuan sewa',
                    alignLabelWithHint: true,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _teks.text = ketentuanSewaDefault.join('\n')),
                    icon: const Icon(Icons.restore, color: _warna),
                    label: const Text('Kembalikan ke ketentuan awal',
                        style: TextStyle(color: _warna)),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Pratinjau untuk pelanggan',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                for (final t in pratinjau)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, size: 16, color: _warna),
                        const SizedBox(width: 8),
                        Expanded(child: Text(t, style: const TextStyle(fontSize: 13))),
                      ],
                    ),
                  ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _warna,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _memuat || _menyimpan ? null : _simpan,
            icon: const Icon(Icons.save_outlined),
            label: Text(_menyimpan ? 'Menyimpan...' : 'Simpan Ketentuan'),
          ),
        ),
      ),
    );
  }
}
