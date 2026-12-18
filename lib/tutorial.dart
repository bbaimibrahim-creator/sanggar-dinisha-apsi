import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _warna = Color(0xFFE91E8C);

String _kunci(String uid) => 'tutorial_selesai_$uid';

Future<void> tampilkanTutorialPertamaKali(BuildContext context, String uid) async {
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kunci(uid)) ?? false) return;
  } catch (_) {}
  if (!context.mounted) return;
  await bukaTutorial(context);
  try {
    await prefs?.setBool(_kunci(uid), true);
  } catch (_) {}
}

Future<void> bukaTutorial(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => const HalamanTutorial()),
    );

class _Langkah {
  const _Langkah(this.ikon, this.judul, this.poin);

  final IconData ikon;
  final String judul;
  final List<String> poin;
}

const daftarLangkahTutorial = [
  _Langkah(Icons.waving_hand_outlined, 'Selamat datang di Sanggar Dinisha', [
    'Lewat aplikasi ini kamu bisa melihat kostum dan memesannya langsung dari HP.',
    'Ikuti panduan singkat ini supaya tidak bingung. Panduan bisa dibuka lagi lewat tombol ? di pojok kanan atas atau tombol "Panduan Penggunaan" di tab Profil.',
  ]),
  _Langkah(Icons.checkroom, '1. Cari kostum di Katalog', [
    'Buka tab Katalog di bagian bawah layar.',
    'Ketik nama kostum di kolom "Cari kostum...".',
    'Atur "Rencana tanggal sewa" dengan tombol Ubah untuk melihat sisa stok pada tanggal itu.',
  ]),
  _Langkah(Icons.shopping_bag_outlined, '2. Buat pesanan', [
    'Ketuk kostum untuk melihat detail, harga, dan aksesorisnya.',
    'Pilih tanggal sewa, tanggal kembali, dan jumlah kostum. Harga dihitung per hari.',
    'Isi nama penyewa dan nomor WhatsApp yang aktif, lalu tekan "Konfirmasi Pesanan".',
    'Simpan nomor pesanan yang muncul.',
  ]),
  _Langkah(Icons.payments_outlined, '3. Bayar DP', [
    'Bayar DP minimal 30% dari total ke Sanggar Dinisha dan sebutkan nomor pesanan.',
    'Pesanan dikonfirmasi setelah DP diverifikasi oleh admin.',
    'Sisa pembayaran dilunasi ke sanggar sebelum kostum dikembalikan.',
  ]),
  _Langkah(Icons.history, '4. Pantau di Riwayat', [
    'Buka tab Riwayat untuk melihat semua pesanan dan statusnya.',
    'Ketuk pesanan untuk melihat detail pembayaran.',
    'Pesanan masih bisa dibatalkan selama DP belum diverifikasi.',
    'Tarik layar ke bawah untuk memperbarui data.',
  ]),
  _Langkah(Icons.assignment_return_outlined, '5. Ambil dan kembalikan kostum', [
    'Ambil kostum di sanggar pada tanggal sewa.',
    'Kembalikan kostum beserta aksesorisnya paling lambat pada tanggal kembali.',
    'Kerusakan atau aksesoris yang hilang dapat dikenakan biaya ganti rugi.',
    'Tab Profil berisi informasi akun dan tombol Keluar.',
  ]),
];

class HalamanTutorial extends StatefulWidget {
  const HalamanTutorial({super.key});

  @override
  State<HalamanTutorial> createState() => _HalamanTutorialState();
}

class _HalamanTutorialState extends State<HalamanTutorial> {
  final _halaman = PageController();
  int _indeks = 0;

  bool get _terakhir => _indeks == daftarLangkahTutorial.length - 1;

  @override
  void dispose() {
    _halaman.dispose();
    super.dispose();
  }

  void _geser(int arah) => _halaman.animateToPage(
        _indeks + arah,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Lewati', style: TextStyle(color: _warna)),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _halaman,
                itemCount: daftarLangkahTutorial.length,
                onPageChanged: (i) => setState(() => _indeks = i),
                itemBuilder: (_, i) {
                  final l = daftarLangkahTutorial[i];
                  return ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                    children: [
                      CircleAvatar(
                        radius: 52,
                        backgroundColor: const Color(0xFFFCE4F1),
                        child: Icon(l.ikon, size: 52, color: _warna),
                      ),
                      const SizedBox(height: 24),
                      Text(l.judul,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 20),
                      for (final p in l.poin)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(Icons.check_circle, size: 18, color: _warna),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Text(p, style: const TextStyle(fontSize: 15))),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < daftarLangkahTutorial.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _indeks ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _indeks ? _warna : Colors.black26,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  if (_indeks > 0)
                    TextButton(onPressed: () => _geser(-1), child: const Text('Kembali')),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _warna),
                    onPressed: _terakhir ? () => Navigator.pop(context) : () => _geser(1),
                    child: Text(_terakhir ? 'Mulai' : 'Lanjut'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
