import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'booking.dart';
import 'auth_validasi.dart';
import 'ketentuan.dart';
import 'kontak.dart';
import 'laporan.dart';
import 'tutorial.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const SanggarApp());
}

class SanggarApp extends StatelessWidget {
  const SanggarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sanggar Dinisha',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE91E8C)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFFF8FC),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _role;
  bool _loading = true;

  Future<void> _muatRole(User user) async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    if (!mounted) return;
    setState(() {
      _role = doc.data()?['role'] as String? ?? 'pelanggan';
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        if (user == null) {
          _loading = false;
          _role = null;
          return const HalamanLogin();
        }
        if (_loading || _role == null) {
          _muatRole(user);
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return HalamanUtama(uid: user.uid, role: _role!, email: user.email ?? '');
      },
    );
  }
}

class HalamanLogin extends StatefulWidget {
  const HalamanLogin({super.key});

  @override
  State<HalamanLogin> createState() => _HalamanLoginState();
}

class _HalamanLoginState extends State<HalamanLogin> {
  final emailC = TextEditingController();
  final passC = TextEditingController();
  final namaC = TextEditingController();
  final kontakC = TextEditingController();
  final konfirmasiC = TextEditingController();
  final kodeC = TextEditingController();

  String? portal;
  bool daftar = false;
  bool kerja = false;
  bool lihatPass = false;
  bool lihatKonfirmasi = false;
  bool setuju = false;

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _bukaGmail() async {
    for (final url in ['googlegmail://', 'https://mail.google.com/mail/']) {
      try {
        if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) return;
      } catch (_) {}
    }
    _pesan('Tidak bisa membuka Gmail. Buka aplikasi email secara manual.');
  }

  Future<void> _lupaPassword() async {
    final c = TextEditingController(text: emailC.text.trim());
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lupa password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Masukkan email akunmu. Kami akan mengirim link untuk membuat password baru.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE91E8C)),
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Kirim link'),
          ),
        ],
      ),
    );
    c.dispose();
    if (email == null) return;
    final salah = validasiEmail(email);
    if (salah != null) {
      _pesan(salah);
      return;
    }
    setState(() => kerja = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      _pesan(pesanErrorAuth(e.code, e.message));
      return;
    } catch (_) {
      _pesan('Gagal mengirim email reset. Coba lagi.');
      return;
    } finally {
      if (mounted) setState(() => kerja = false);
    }
    if (!mounted) return;
    emailC.text = email;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.mark_email_read_outlined, color: Color(0xFFE91E8C), size: 48),
        title: const Text('Cek email kamu'),
        content: Text(
          'Link reset password sudah dikirim ke $email. Buka email tersebut, ketuk link-nya, '
          'lalu buat password baru. Jika tidak ada di Kotak Masuk, cek folder Spam.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE91E8C)),
            onPressed: () {
              Navigator.pop(ctx);
              _bukaGmail();
            },
            icon: const Icon(Icons.mail_outline),
            label: const Text('Buka Gmail'),
          ),
        ],
      ),
    );
  }

  String? _validasi() {
    if (portal == null) return 'Pilih jenis akun terlebih dahulu';
    final email = validasiEmail(emailC.text);
    if (email != null) return email;
    final pass = validasiPassword(passC.text);
    if (pass != null) return pass;
    if (!daftar) return null;
    final nama = validasiNama(namaC.text);
    if (nama != null) return nama;
    final kontak = validasiKontak(kontakC.text);
    if (kontak != null) return kontak;
    if (portal != 'pelanggan') {
      final kode = validasiKodeStaf(kodeC.text);
      if (kode != null) return kode;
    }
    final konfirmasi = validasiKonfirmasi(passC.text, konfirmasiC.text);
    if (konfirmasi != null) return konfirmasi;
    if (!setuju) return 'Kamu harus menyetujui ketentuan penggunaan';
    return null;
  }

  Future<void> _tampilkanSyarat() async {
    final staf = portal == 'asisten' || portal == 'admin';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ketentuan Penggunaan'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                staf
                    ? 'Ketentuan ini berlaku untuk akun staf Sanggar Dinisha:'
                    : 'Ketentuan ini berlaku untuk akun pelanggan Sanggar Dinisha:',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              if (staf) ...[
                const Text('1. Akun staf dipakai untuk mengelola kostum dan pesanan sesuai peran.'),
                const SizedBox(height: 6),
                const Text('2. Asisten hanya dapat mengubah status ketersediaan kostum.'),
                const SizedBox(height: 6),
                const Text('3. Admin dapat mengelola data kostum, pesanan, dan laporan.'),
                const SizedBox(height: 6),
                const Text('4. Jangan membagikan kode akses staf kepada orang lain.'),
                const SizedBox(height: 6),
                const Text('5. Data pelanggan hanya dipakai untuk keperluan operasional.'),
                const SizedBox(height: 6),
                const Text('6. Aplikasi ini masih berupa prototype untuk keperluan tugas.'),
              ] else ...[
                const Text('1. Akun digunakan untuk memesan dan melihat status penyewaan kostum.'),
                const SizedBox(height: 6),
                const Text('2. Nama, email, dan nomor telepon dipakai Pemilik untuk mengelola pesanan.'),
                const SizedBox(height: 6),
                const Text('3. DP minimal 30% dari total sewa dan diverifikasi oleh Pemilik.'),
                const SizedBox(height: 6),
                const Text('4. Pembayaran dilakukan manual di luar aplikasi; aplikasi tidak memproses uang.'),
                const SizedBox(height: 6),
                const Text('5. Kostum dan aksesoris wajib dikembalikan dalam keadaan lengkap.'),
                const SizedBox(height: 6),
                const Text('6. Aplikasi ini masih berupa prototype untuk keperluan tugas.'),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  Future<void> _kirim() async {
    final error = _validasi();
    if (error != null) {
      _pesan(error);
      return;
    }

    setState(() => kerja = true);
    try {
      if (daftar) {
        final peran = peranDariPortal(portal!);
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: emailC.text.trim(),
          password: passC.text,
        );
        final data = <String, dynamic>{
          'role': peran,
          'email': emailC.text.trim(),
          'nama': namaC.text.trim(),
          'kontak': kontakC.text.trim(),
          'dibuatPada': FieldValue.serverTimestamp(),
        };
        if (peran != 'pelanggan') data['kodeAkses'] = kodeC.text.trim();
        final doc = FirebaseFirestore.instance.collection('users').doc(cred.user!.uid);
        await doc.set(data);
        if (peran != 'pelanggan') {
          // Kode hanya dipakai untuk verifikasi aturan Firestore, lalu dihapus.
          try {
            await doc.update({'kodeAkses': FieldValue.delete()});
          } catch (_) {}
        }
        await Future.delayed(const Duration(milliseconds: 500));
      } else {
        final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: emailC.text.trim(),
          password: passC.text,
        );
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(cred.user!.uid)
            .get();
        final peran = doc.data()?['role'] as String? ?? 'pelanggan';
        if (!portalSesuaiPeran(portal!, peran)) {
          await FirebaseAuth.instance.signOut();
          _pesan(
            'Akun ini terdaftar sebagai ${labelPeranAkun(peran)}, '
            'bukan ${labelPortal(portal!)}.',
          );
          return;
        }
        await Future.delayed(const Duration(milliseconds: 800));
      }
    } on FirebaseAuthException catch (e) {
      _pesan(pesanErrorAuth(e.code, e.message));
    } catch (_) {
      _pesan('Gagal memproses akun. Coba lagi.');
    } finally {
      if (mounted) setState(() => kerja = false);
    }
  }

  Widget _field({
    required String label,
    required IconData ikon,
    required TextEditingController controller,
    bool rahasia = false,
    bool? terlihat,
    VoidCallback? onMata,
    TextInputType? keyboard,
  }) {
    return TextField(
      controller: controller,
      obscureText: rahasia && !(terlihat ?? false),
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(ikon, color: const Color(0xFFE91E8C)),
        suffixIcon: rahasia
            ? IconButton(
                icon: Icon((terlihat ?? false) ? Icons.visibility_off : Icons.visibility),
                tooltip: (terlihat ?? false) ? 'Sembunyikan kata sandi' : 'Lihat kata sandi',
                onPressed: onMata,
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  void _pilihPortal(String p) {
    setState(() {
      portal = p;
      daftar = false;
      setuju = false;
      kodeC.clear();
    });
  }

  Widget _kartuPortal({
    required String id,
    required IconData ikon,
    required String judul,
    required String keterangan,
    required Color warna,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _pilihPortal(id),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: warna.withValues(alpha: 0.12),
                child: Icon(ikon, color: warna),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(judul,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(keterangan,
                        style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFCE4F1), Colors.white],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Container(
                    width: 140,
                    height: 140,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0x26E91E8C), blurRadius: 18)],
                    ),
                    child: ClipOval(
                      child: Image.asset('assets/logo.png', fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Sanggar Dinisha',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  Text(
                    portal == null
                        ? 'Pilih jenis akun untuk masuk'
                        : daftar
                            ? 'Daftar akun ${labelPortal(portal!)}'
                            : 'Masuk sebagai ${labelPortal(portal!)}',
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                  if (portal == null) ...[
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Mau masuk sebagai siapa?',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _kartuPortal(
                      id: 'pelanggan',
                      ikon: Icons.person_outline,
                      judul: 'Pengguna',
                      keterangan: 'Pesan kostum dan lihat riwayat sewa',
                      warna: const Color(0xFFE91E8C),
                    ),
                    _kartuPortal(
                      id: 'asisten',
                      ikon: Icons.badge_outlined,
                      judul: 'Asisten',
                      keterangan: 'Kelola status kostum dan pesanan',
                      warna: Colors.blueGrey,
                    ),
                    _kartuPortal(
                      id: 'admin',
                      ikon: Icons.admin_panel_settings_outlined,
                      judul: 'Admin',
                      keterangan: 'Kelola kostum, pesanan, dan laporan',
                      warna: Colors.deepPurple,
                    ),
                  ] else ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: kerja
                            ? null
                            : () => setState(() {
                                  portal = null;
                                  daftar = false;
                                  setuju = false;
                                }),
                        icon: const Icon(Icons.swap_horiz, size: 18),
                        label: const Text('Ganti jenis akun'),
                      ),
                    ),
                    Card(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            if (daftar) ...[
                              _field(
                                label: 'Nama lengkap',
                                ikon: Icons.person_outline,
                                controller: namaC,
                              ),
                              const SizedBox(height: 12),
                            ],
                            _field(
                              label: 'Email',
                              ikon: Icons.email_outlined,
                              controller: emailC,
                              keyboard: TextInputType.emailAddress,
                            ),
                            const SizedBox(height: 12),
                            if (daftar) ...[
                              _field(
                                label: 'Nomor telepon',
                                ikon: Icons.phone_outlined,
                                controller: kontakC,
                                keyboard: TextInputType.phone,
                              ),
                              const SizedBox(height: 12),
                              if (portal != 'pelanggan') ...[
                                _field(
                                  label: 'Kode akses staf',
                                  ikon: Icons.vpn_key_outlined,
                                  controller: kodeC,
                                ),
                                const SizedBox(height: 12),
                              ],
                            ],
                            _field(
                              label: 'Kata sandi',
                              ikon: Icons.lock_outline,
                              controller: passC,
                              rahasia: true,
                              terlihat: lihatPass,
                              onMata: () =>
                                  setState(() => lihatPass = !lihatPass),
                            ),
                            if (!daftar)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: kerja ? null : _lupaPassword,
                                  child: const Text('Lupa password?',
                                      style:
                                          TextStyle(color: Color(0xFFE91E8C))),
                                ),
                              )
                            else
                              const SizedBox(height: 12),
                            if (daftar) ...[
                              _field(
                                label: 'Ulangi kata sandi',
                                ikon: Icons.lock_outline,
                                controller: konfirmasiC,
                                rahasia: true,
                                terlihat: lihatKonfirmasi,
                                onMata: () => setState(
                                    () => lihatKonfirmasi = !lihatKonfirmasi),
                              ),
                              const SizedBox(height: 8),
                              CheckboxListTile(
                                value: setuju,
                                contentPadding: EdgeInsets.zero,
                                title: GestureDetector(
                                  onTap: _tampilkanSyarat,
                                  child: const Text.rich(
                                    TextSpan(
                                      text: 'Saya menyetujui ',
                                      children: [
                                        TextSpan(
                                          text: 'ketentuan penggunaan',
                                          style: TextStyle(
                                            color: Color(0xFFE91E8C),
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ],
                                    ),
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                onChanged: (v) =>
                                    setState(() => setuju = v ?? false),
                              ),
                            ],
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFE91E8C),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: kerja ? null : _kirim,
                                child: kerja
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: const [
                                          SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          Text('Memproses...'),
                                        ],
                                      )
                                    : Text(daftar ? 'DAFTAR' : 'MASUK'),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  setState(() => daftar = !daftar),
                              child: Text(daftar
                                  ? 'Sudah punya akun? Masuk'
                                  : 'Belum punya akun? Daftar'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Dengan menggunakan akun yang berlokasi di Indonesia, kamu menyetujui Ketentuan Layanan dan Kebijakan Privasi kami.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HalamanUtama extends StatefulWidget {
  const HalamanUtama({
    super.key,
    required this.uid,
    required this.role,
    required this.email,
  });

  final String uid;
  final String role;
  final String email;

  @override
  State<HalamanUtama> createState() => _HalamanUtamaState();
}

class _HalamanUtamaState extends State<HalamanUtama> {
  int tab = 0;
  int refresh = 0;

  bool get admin => widget.role == 'pemilik' || widget.role == 'asisten';
  bool get pemilik => widget.role == 'pemilik';

  void pindahTab(int index) => setState(() => tab = index);

  @override
  void initState() {
    super.initState();
    if (!admin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) tampilkanTutorialPertamaKali(context, widget.uid);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final halaman = admin
        ? <Widget>[
            BerandaAdmin(
              pemilik: pemilik,
              refresh: refresh,
              onPindahTab: pindahTab,
            ),
            HalamanPesanan(
              pemilik: pemilik,
              bolehHapus: pemilik,
              refresh: refresh,
            ),
            HalamanKostum(pemilik: pemilik, refresh: refresh),
            HalamanProfil(uid: widget.uid, email: widget.email, role: widget.role),
          ]
        : <Widget>[
            HalamanKatalog(uid: widget.uid, refresh: refresh),
            HalamanRiwayat(uid: widget.uid, refresh: refresh),
            HalamanProfil(uid: widget.uid, email: widget.email, role: widget.role),
          ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sanggar Dinisha'),
        backgroundColor: const Color(0xFFE91E8C),
        foregroundColor: Colors.white,
        actions: [
          if (!admin)
            IconButton(
              tooltip: 'Panduan',
              icon: const Icon(Icons.help_outline),
              onPressed: () => bukaTutorial(context),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFFE91E8C),
        onRefresh: () async {
          setState(() => refresh++);
          await Future.delayed(const Duration(milliseconds: 300));
        },
        child: halaman[tab],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: pindahTab,
        destinations: admin
            ? const [
                NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Beranda'),
                NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Pesanan'),
                NavigationDestination(icon: Icon(Icons.checkroom), label: 'Kostum'),
                NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profil'),
              ]
            : const [
                NavigationDestination(icon: Icon(Icons.checkroom), label: 'Katalog'),
                NavigationDestination(icon: Icon(Icons.history), label: 'Riwayat'),
                NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profil'),
              ],
      ),
    );
  }
}

Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _dokumen(String koleksi) async {
  final snap = await FirebaseFirestore.instance.collection(koleksi).get();
  return snap.docs;
}

String _pesanGagalMuat(Object? e) {
  if (e is TimeoutException) {
    return 'Koneksi terlalu lama. Periksa internet lalu coba lagi.';
  }
  if (e is FirebaseException && e.code == 'permission-denied') {
    return 'Akses data ditolak. Pastikan Firestore Rules sudah dipublish.';
  }
  if (e is FirebaseException && e.code == 'unavailable') {
    return 'Server tidak dapat dihubungi. Periksa internet lalu coba lagi.';
  }
  return 'Gagal memuat data: $e';
}

Widget _gagalMuat(Object? error, VoidCallback onUlang) => ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 60),
        const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
        const SizedBox(height: 12),
        Text(_pesanGagalMuat(error), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE91E8C)),
            onPressed: onUlang,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ),
      ],
    );

Future<String?> _pilihFoto(BuildContext context) async {
  final sumber = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Sumber foto'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library, color: Color(0xFFE91E8C)),
            title: const Text('Galeri'),
            onTap: () => Navigator.pop(ctx, 'galeri'),
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt, color: Color(0xFFE91E8C)),
            title: const Text('Kamera'),
            onTap: () => Navigator.pop(ctx, 'kamera'),
          ),
          ListTile(
            leading: const Icon(Icons.folder_open, color: Color(0xFFE91E8C)),
            title: const Text('File'),
            onTap: () => Navigator.pop(ctx, 'file'),
          ),
        ],
      ),
    ),
  );
  if (sumber == null || !context.mounted) return null;

  try {
    if (sumber == 'file') {
      final hasil = await FilePicker.pickFiles(type: FileType.image);
      if (hasil.isEmpty) return null;
      return hasil.first.path;
    }
    final hasil = await ImagePicker().pickImage(
      source: sumber == 'kamera' ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 800,
      maxHeight: 800,
    );
    return hasil?.path;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuka gambar: $e')),
      );
    }
    return null;
  }
}

const int _batasUkuranFoto = 600 * 1024;

Future<String> _fotoKeDataUri(String path) async {
  final bytes = await File(path).readAsBytes();
  if (bytes.length > _batasUkuranFoto) {
    throw Exception(
        'Ukuran foto ${(bytes.length / 1024).round()} KB, maksimal 600 KB. '
        'Pilih foto lewat Galeri/Kamera agar dikompres otomatis.');
  }
  final ext = path.toLowerCase();
  final mime = ext.endsWith('.png')
      ? 'image/png'
      : ext.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
  return 'data:$mime;base64,${base64Encode(bytes)}';
}

final Map<String, Uint8List> _cacheFoto = {};

Uint8List? _bytesDataUri(String url) {
  final cached = _cacheFoto[url];
  if (cached != null) return cached;
  try {
    final bytes = base64Decode(url.substring(url.indexOf(',') + 1));
    if (_cacheFoto.length > 60) _cacheFoto.clear();
    return _cacheFoto[url] = bytes;
  } catch (_) {
    return null;
  }
}

Future<void> _hapusFoto(String url) async {
  if (!url.startsWith('http')) return;
  try {
    await FirebaseStorage.instance.refFromURL(url).delete();
  } catch (_) {}
}

Widget _gambarKostum(
  String? url, {
  double width = 58,
  double height = 72,
  double radius = 12,
}) {
  Widget placeholder = Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFFCE4F1),
      borderRadius: BorderRadius.circular(radius),
    ),
    child: const Icon(Icons.checkroom, color: Color(0xFFE91E8C), size: 30),
  );
  if (url == null || url.isEmpty) return placeholder;
  if (url.startsWith('data:image')) {
    final bytes = _bytesDataUri(url);
    if (bytes == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.memory(
        bytes,
        width: width,
        height: height,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: Image.network(
      url,
      width: width,
      height: height,
      fit: BoxFit.cover,
      loadingBuilder: (_, child, progress) => progress == null
          ? child
          : Container(
              width: width,
              height: height,
              color: const Color(0xFFFCE4F1),
              alignment: Alignment.center,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
      errorBuilder: (_, _, _) => placeholder,
    ),
  );
}

DateTime _hariIni() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String _rupiah(num? nilai) {
  final angka = (nilai ?? 0).round().abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < angka.length; i++) {
    if (i > 0 && (angka.length - i) % 3 == 0) buf.write('.');
    buf.write(angka[i]);
  }
  return '${(nilai ?? 0) < 0 ? '-' : ''}Rp$buf';
}

DateTime _tanggal(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.now();
}

Pesanan _pesananDari(QueryDocumentSnapshot<Map<String, dynamic>> d) {
  final x = d.data();
  return Pesanan(
    id: d.id,
    idKostum: x['idKostum'] ?? '',
    namaPelanggan: x['namaPelanggan'] ?? '',
    kontak: x['kontak'] ?? '',
    tanggalSewa: _tanggal(x['tanggalSewa']),
    tanggalKembali: _tanggal(x['tanggalKembali']),
    dibuatPada: _tanggal(x['dibuatPada']),
    total: (x['total'] as num?)?.toDouble() ?? 0,
    status: switch (x['status']) {
      'disewa' => StatusPesanan.disewa,
      'selesai' => StatusPesanan.selesai,
      'dibatalkan' => StatusPesanan.dibatalkan,
      _ => StatusPesanan.sudahDibooking,
    },
    selesaiPada: x['selesaiPada'] == null ? null : _tanggal(x['selesaiPada']),
    dibatalkanPada: x['dibatalkanPada'] == null ? null : _tanggal(x['dibatalkanPada']),
    alasanBatal: x['alasanBatal'] as String?,
    dpDibayar: (x['dpDibayar'] as num?)?.toDouble(),
    dpDiverifikasiPada: x['dpDiverifikasiPada'] == null
        ? null
        : _tanggal(x['dpDiverifikasiPada']),
    jumlahPelunasan: (x['jumlahPelunasan'] as num?)?.toDouble(),
    tanggalPelunasan: x['tanggalPelunasan'] == null
        ? null
        : _tanggal(x['tanggalPelunasan']),
    lunas: x['lunas'] == true || x['status'] == 'lunas',
    jumlah: (x['jumlah'] as num?)?.toInt() ?? 1,
  );
}

String _fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';

Widget _detailBaris(String label, String nilai) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ),
          Expanded(child: Text(nilai, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );

const _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _fmtPanjang(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${_namaBulan[d.month - 1]} ${d.year}';

Color _warnaStatus(Pesanan p) {
  if (p.status == StatusPesanan.dibatalkan) return Colors.grey.shade300;
  if (p.status == StatusPesanan.selesai) return Colors.blue.shade100;
  if (p.lunas) return Colors.green.shade100;
  if (p.status == StatusPesanan.disewa) return Colors.pink.shade100;
  return Colors.orange.shade100;
}

Future<bool> _batalkanPesananDialog(
  BuildContext context,
  Pesanan p, {
  required bool olehAdmin,
}) async {
  if (!bolehDibatalkan(p, olehAdmin: olehAdmin)) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Pesanan tidak bisa dibatalkan karena DP sudah diverifikasi. '
            'Hubungi admin Sanggar Dinisha.')));
    return false;
  }
  final alasanC = TextEditingController();
  final yakin = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Batalkan pesanan?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pesanan ${p.namaPelanggan} (${_fmt(p.tanggalSewa)}) akan dibatalkan '
              'dan stok kostum kembali tersedia.'),
          const SizedBox(height: 8),
          TextField(
            controller: alasanC,
            decoration: const InputDecoration(labelText: 'Alasan pembatalan'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Tidak')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Ya, batalkan'),
        ),
      ],
    ),
  );
  if (yakin != true) return false;
  try {
    await FirebaseFirestore.instance.collection('bookings').doc(p.id).update({
      'status': 'dibatalkan',
      'dibatalkanPada': FieldValue.serverTimestamp(),
      'alasanBatal': alasanC.text.trim(),
      'dibatalkanOleh': olehAdmin ? 'admin' : 'pelanggan',
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pesanan dibatalkan')));
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal membatalkan: $e')));
    }
    return false;
  }
}

Future<bool> tampilkanDetailPesanan(
  BuildContext context,
  Pesanan pesanan, {
  required bool tampilkanLokasi,
}) async {
  final olehAdmin = tampilkanLokasi;
  Map<String, dynamic>? kostum;
  try {
    final doc = await FirebaseFirestore.instance
        .collection('costumes')
        .doc(pesanan.idKostum)
        .get();
    kostum = doc.data();
  } catch (_) {
    kostum = null;
  }
  var kondisi = <Map<String, dynamic>>[];
  if (olehAdmin) {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('conditions')
          .where('bookingId', isEqualTo: pesanan.id)
          .get();
      kondisi = snap.docs.map((d) => d.data()).toList()
        ..sort((a, b) => _tanggal(a['dibuatPada']).compareTo(_tanggal(b['dibuatPada'])));
    } catch (_) {}
  }
  if (!context.mounted) return false;

  final aksesoris = (kostum?['aksesoris'] as List?)?.join(', ') ?? '-';
  final aktif = pesananAktif(pesanan);
  final sudahAmbil = kondisi.any((k) => k['jenis'] == 'pengambilan');

  final aksi = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: const [
          Icon(Icons.receipt_long, color: Color(0xFFE91E8C)),
          SizedBox(width: 8),
          Text('Detail Pesanan'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Chip(label: Text(teksStatusPesanan(pesanan)), backgroundColor: _warnaStatus(pesanan)),
            const SizedBox(height: 10),
            _detailBaris('ID pesanan', pesanan.id),
            _detailBaris('Pelanggan', pesanan.namaPelanggan),
            _detailBaris('No. WhatsApp', pesanan.kontak),
            _detailBaris('Kostum', kostum?['nama'] ?? pesanan.idKostum),
            _detailBaris('Jumlah', '${pesanan.jumlah} kostum'),
            _detailBaris('Kategori', kostum?['kategori'] ?? '-'),
            if (tampilkanLokasi) _detailBaris('Lokasi', kostum?['lokasi'] ?? '-'),
            _detailBaris('Aksesoris', aksesoris),
            _detailBaris('Tanggal sewa', _fmt(pesanan.tanggalSewa)),
            _detailBaris('Tanggal kembali', _fmt(pesanan.tanggalKembali)),
            _detailBaris('Total sewa', _rupiah(pesanan.total)),
            _detailBaris('DP minimum', _rupiah(hitungDPMinimum(pesanan.total))),
            _detailBaris('DP diterima',
                pesanan.dpDibayar == null ? '-' : _rupiah(pesanan.dpDibayar)),
            _detailBaris('DP diverifikasi',
                pesanan.dpDiverifikasiPada == null ? '-' : _fmt(pesanan.dpDiverifikasiPada!)),
            _detailBaris('Pelunasan',
                pesanan.jumlahPelunasan == null ? '-' : _rupiah(pesanan.jumlahPelunasan)),
            _detailBaris('Sisa pembayaran',
                pesanan.lunas ? 'Lunas' : _rupiah(pesanan.sisaPembayaran)),
            if (olehAdmin && pesanan.status == StatusPesanan.disewa && !pesanan.lunas)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Catat pelunasan dulu sebelum mencatat pengembalian.',
                  style: TextStyle(fontSize: 12, color: Colors.red),
                ),
              ),
            _detailBaris('Dibuat', _fmt(pesanan.dibuatPada)),
            if (pesanan.status == StatusPesanan.selesai)
              _detailBaris('Selesai',
                  pesanan.selesaiPada == null ? '-' : _fmt(pesanan.selesaiPada!)),
            if (pesanan.status == StatusPesanan.dibatalkan) ...[
              _detailBaris('Dibatalkan',
                  pesanan.dibatalkanPada == null ? '-' : _fmt(pesanan.dibatalkanPada!)),
              _detailBaris('Alasan',
                  (pesanan.alasanBatal ?? '').isEmpty ? '-' : pesanan.alasanBatal!),
            ],
            if (olehAdmin) ...[
              const Divider(height: 24),
              const Text('Catatan Kondisi',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              if (kondisi.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Belum ada catatan', style: TextStyle(color: Colors.grey)),
                ),
              ...kondisi.map((k) {
                final bermasalah = (k['bermasalah'] as List?)?.join(', ') ?? '';
                final biaya = (k['biayaGanti'] as num?) ?? 0;
                final catatan = (k['catatan'] as String? ?? '').trim();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${k['jenis'] == 'pengembalian' ? 'Pengembalian' : k['jenis'] == 'pengambilan' ? 'Pengambilan' : 'Pemeriksaan'}'
                    ' (${_fmt(_tanggal(k['dibuatPada']))}): '
                    '${bermasalah.isEmpty ? 'lengkap & baik' : 'bermasalah: $bermasalah'}'
                    '${biaya > 0 ? ' • ganti rugi ${_rupiah(biaya)}' : ''}'
                    '${catatan.isEmpty ? '' : ' • $catatan'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        if (aktif && bolehDibatalkan(pesanan, olehAdmin: olehAdmin))
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, 'batal'),
            child: const Text('Batalkan'),
          ),
        if (olehAdmin && pesanan.status == StatusPesanan.disewa && !sudahAmbil)
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'pengambilan'),
            child: const Text('Catat Pengambilan'),
          ),
        if (olehAdmin && bolehDikembalikan(pesanan))
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'pengembalian'),
            child: const Text('Catat Pengembalian'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
  if (!context.mounted || aksi == null) return false;
  if (aksi == 'batal') {
    return _batalkanPesananDialog(context, pesanan, olehAdmin: olehAdmin);
  }
  final hasil = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (_) => FormKondisi(
        pesanan: pesanan,
        kostum: kostum,
        jenis: aksi,
      ),
    ),
  );
  return hasil == true;
}

class FormKondisi extends StatefulWidget {
  const FormKondisi({
    super.key,
    required this.pesanan,
    required this.kostum,
    required this.jenis,
  });

  final Pesanan pesanan;
  final Map<String, dynamic>? kostum;
  final String jenis;

  @override
  State<FormKondisi> createState() => _FormKondisiState();
}

class _FormKondisiState extends State<FormKondisi> {
  late final List<String> aksesoris =
      (widget.kostum?['aksesoris'] as List?)?.whereType<String>().toList() ?? [];
  late final Set<String> baik = {...aksesoris};
  final catatanC = TextEditingController();
  final biayaC = TextEditingController(text: '0');
  bool menyimpan = false;

  bool get pengembalian => widget.jenis == 'pengembalian';

  Future<void> _simpan() async {
    setState(() => menyimpan = true);
    try {
      final biaya = double.tryParse(biayaC.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      await FirebaseFirestore.instance.collection('conditions').add({
        'bookingId': widget.pesanan.id,
        'idKostum': widget.pesanan.idKostum,
        'jenis': widget.jenis,
        'yangDicek': baik.toList(),
        'bermasalah': aksesoris.where((a) => !baik.contains(a)).toList(),
        'catatan': catatanC.text.trim(),
        if (pengembalian) 'biayaGanti': biaya,
        'dibuatPada': FieldValue.serverTimestamp(),
      });
      if (pengembalian) {
        await FirebaseFirestore.instance
            .collection('bookings')
            .doc(widget.pesanan.id)
            .update({
          'status': 'selesai',
          'selesaiPada': FieldValue.serverTimestamp(),
          if (biaya > 0) 'biayaGanti': biaya,
        });
        if (widget.pesanan.idKostum.isNotEmpty) {
          await FirebaseFirestore.instance
              .collection('costumes')
              .doc(widget.pesanan.idKostum)
              .update({'status': teksStatusKostum(StatusKostum.dalamPencucian)});
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(pengembalian
              ? 'Pengembalian dicatat, pesanan selesai, kostum masuk pencucian'
              : 'Kondisi pengambilan dicatat')));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    } finally {
      if (mounted) setState(() => menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pesanan;
    return Scaffold(
      appBar: AppBar(
        title: Text(pengembalian ? 'Catat Pengembalian' : 'Catat Pengambilan'),
        backgroundColor: const Color(0xFFE91E8C),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: _gambarKostum(widget.kostum?['fotoUrl'] as String?, width: 52, height: 52),
              title: Text('${widget.kostum?['nama'] ?? p.idKostum} × ${p.jumlah}'),
              subtitle: Text('${p.namaPelanggan} • ${_fmt(p.tanggalSewa)} - ${_fmt(p.tanggalKembali)}'),
            ),
          ),
          if (pengembalian && !p.lunas)
            Card(
              color: Colors.orange.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text('Pesanan belum lunas. Sisa pembayaran ${_rupiah(p.sisaPembayaran)}.'),
              ),
            ),
          const SizedBox(height: 8),
          const Text('Centang aksesoris yang lengkap dan dalam kondisi baik:',
              style: TextStyle(fontWeight: FontWeight.bold)),
          if (aksesoris.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Kostum ini tidak punya daftar aksesoris.'),
            ),
          ...aksesoris.map((a) => CheckboxListTile(
                title: Text(a),
                subtitle: baik.contains(a)
                    ? null
                    : const Text('Hilang / rusak', style: TextStyle(color: Colors.red)),
                value: baik.contains(a),
                onChanged: (v) => setState(() => v == true ? baik.add(a) : baik.remove(a)),
              )),
          if (pengembalian)
            TextField(
              controller: biayaC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Biaya ganti rugi (sesuai harga barang)',
                prefixText: 'Rp ',
              ),
            ),
          TextField(
            controller: catatanC,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Catatan kondisi'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE91E8C),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: menyimpan ? null : _simpan,
            child: Text(menyimpan
                ? 'MENYIMPAN...'
                : pengembalian
                    ? 'SIMPAN & SELESAIKAN PESANAN'
                    : 'SIMPAN KONDISI'),
          ),
        ],
      ),
    );
  }
}

class HalamanRiwayatPesanan extends StatefulWidget {
  const HalamanRiwayatPesanan({super.key});

  @override
  State<HalamanRiwayatPesanan> createState() => _HalamanRiwayatPesananState();
}

class _HalamanRiwayatPesananState extends State<HalamanRiwayatPesanan> {
  DateTime? tanggal = _hariIni();
  int muatUlang = 0;

  Future<void> _pilihTanggal() async {
    final hasil = await showDatePicker(
      context: context,
      initialDate: tanggal ?? _hariIni(),
      firstDate: DateTime(2024),
      lastDate: _hariIni().add(const Duration(days: 365)),
    );
    if (hasil != null) setState(() => tanggal = hasil);
  }

  Widget _daftar(List<Pesanan> semua, Map<String, Map<String, dynamic>> kostum,
      StatusPesanan status) {
    final daftar = filterRiwayat(semua, status, tanggal);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Row(
          children: [
            TextButton(
              onPressed: _pilihTanggal,
              style: TextButton.styleFrom(foregroundColor: Colors.black87),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(tanggal == null ? 'Semua tanggal' : _fmtPanjang(tanggal!),
                      style: const TextStyle(fontSize: 16)),
                  const Icon(Icons.keyboard_arrow_down),
                ],
              ),
            ),
            const Spacer(),
            if (tanggal != null)
              TextButton(
                onPressed: () => setState(() => tanggal = null),
                child: const Text('Lihat semua'),
              ),
          ],
        ),
        if (daftar.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: Column(
              children: [
                Icon(Icons.receipt_long, size: 72, color: Colors.black26),
                SizedBox(height: 12),
                Text('Tidak ada riwayat pesanan', style: TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        ...daftar.map((p) {
          final k = kostum[p.idKostum];
          return Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: _gambarKostum(k?['fotoUrl'] as String?, width: 52, height: 52),
              title: Text('${k?['nama'] ?? p.idKostum} × ${p.jumlah}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${p.namaPelanggan} • ${_fmt(p.tanggalSewa)} - ${_fmt(p.tanggalKembali)}\n'
                '${status == StatusPesanan.dibatalkan ? 'Alasan: ${(p.alasanBatal ?? '').isEmpty ? '-' : p.alasanBatal}' : 'Total ${_rupiah(p.total)}'}',
              ),
              isThreeLine: true,
              trailing: Text(_fmt(tanggalRiwayat(p)),
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
              onTap: () => tampilkanDetailPesanan(context, p, tampilkanLokasi: true),
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Riwayat Pesanan'),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black87,
          bottom: const TabBar(
            labelColor: Color(0xFFE91E8C),
            indicatorColor: Color(0xFFE91E8C),
            unselectedLabelColor: Colors.grey,
            tabs: [Tab(text: 'Selesai'), Tab(text: 'Dibatalkan')],
          ),
        ),
        body: FutureBuilder<List<List<QueryDocumentSnapshot<Map<String, dynamic>>>>>(
          key: ValueKey(muatUlang),
          future: Future.wait([_dokumen('bookings'), _dokumen('costumes')])
              .timeout(const Duration(seconds: 20)),
          builder: (context, snap) {
            if (snap.hasError) {
              return _gagalMuat(snap.error, () => setState(() => muatUlang++));
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final semua = snap.data![0].map(_pesananDari).toList();
            final kostum = {for (final d in snap.data![1]) d.id: d.data()};
            return TabBarView(
              children: [
                _daftar(semua, kostum, StatusPesanan.selesai),
                _daftar(semua, kostum, StatusPesanan.dibatalkan),
              ],
            );
          },
        ),
      ),
    );
  }
}

class BerandaAdmin extends StatelessWidget {
  const BerandaAdmin({
    super.key,
    required this.pemilik,
    required this.refresh,
    required this.onPindahTab,
  });

  final bool pemilik;
  final int refresh;
  final ValueChanged<int> onPindahTab;

  Widget _kartu(
    BuildContext context, {
    required String label,
    required int jumlah,
    required IconData ikon,
    required Color warna,
    required int tab,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () => onPindahTab(tab),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.pink.shade100.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ikon, color: warna, size: 26),
              const SizedBox(height: 10),
              Text(
                '$jumlah',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: warna,
                ),
              ),
              Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<List<QueryDocumentSnapshot<Map<String, dynamic>>>>>(
      key: ValueKey(refresh),
      future: Future.wait([_dokumen('bookings'), _dokumen('costumes')]),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final pesanan = snap.data![0].map(_pesananDari).toList();
        final kostum = snap.data![1];
        final r = ringkasanPenyewaan(pesanan);

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            InkWell(
              onTap: () => onPindahTab(1),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE91E8C), Color(0xFFF48FB1)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pemilik ? 'Halo, Pemilik' : 'Halo, Asisten',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ringkasan Penyewaan',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '${r['total']} pesanan aktif',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${r['menungguDP']} menunggu DP • ${r['disewa']} disewa • ${r['lunas']} lunas',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Icon(Icons.refresh, color: Colors.white70, size: 14),
                      SizedBox(width: 6),
                      Text(
                        'Tarik ke bawah untuk menyegarkan data',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _kartu(
                  context,
                  label: 'Menunggu DP',
                  jumlah: r['menungguDP'] ?? 0,
                  ikon: Icons.pending_actions,
                  warna: const Color(0xFFE91E8C),
                  tab: 1,
                ),
                const SizedBox(width: 12),
                _kartu(
                  context,
                  label: 'Sedang Disewa',
                  jumlah: r['disewa'] ?? 0,
                  ikon: Icons.checkroom,
                  warna: const Color(0xFF7B1FA2),
                  tab: 1,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _kartu(
                  context,
                  label: 'Pelunasan Lunas',
                  jumlah: r['lunas'] ?? 0,
                  ikon: Icons.verified_outlined,
                  warna: const Color(0xFF2E7D32),
                  tab: 1,
                ),
                const SizedBox(width: 12),
                _kartu(
                  context,
                  label: 'Total Kostum',
                  jumlah: kostum.length,
                  ikon: Icons.inventory_2_outlined,
                  warna: const Color(0xFF1565C0),
                  tab: 2,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: const Icon(Icons.add_circle_outline, color: Color(0xFFE91E8C)),
                title: const Text('Catat Pesanan Manual'),
                subtitle: const Text('Dari WhatsApp, Instagram, atau datang langsung'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const FormPesananManual()),
                ),
              ),
            ),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: const Icon(Icons.history, color: Color(0xFFE91E8C)),
                title: const Text('Riwayat Pesanan'),
                subtitle: const Text('Pesanan selesai dan dibatalkan per tanggal'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HalamanRiwayatPesanan()),
                ),
              ),
            ),
            if (pemilik)
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  leading: const Icon(Icons.edit_outlined, color: Color(0xFFE91E8C)),
                  title: const Text('Kelola Data Kostum'),
                  subtitle: const Text('Stok, aksesoris, lokasi, dan status'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onPindahTab(2),
                ),
              ),
          ],
        );
      },
    );
  }
}

class FormPesananManual extends StatefulWidget {
  const FormPesananManual({super.key});

  @override
  State<FormPesananManual> createState() => _FormPesananManualState();
}

class _FormPesananManualState extends State<FormPesananManual> {
  final namaC = TextEditingController();
  final kontakC = TextEditingController();
  String? kostumId;
  DateTime sewa = _hariIni().add(const Duration(days: 3));
  DateTime kembali = _hariIni().add(const Duration(days: 4));
  int jumlah = 1;
  bool menyimpan = false;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> kostum = [];
  List<Pesanan> pesanan = [];

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    namaC.dispose();
    kontakC.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final docs = await _dokumen('costumes');
    final booking = await _dokumen('bookings');
    if (!mounted) return;
    setState(() {
      kostum = docs;
      pesanan = booking.map(_pesananDari).toList();
      if (docs.isNotEmpty) kostumId ??= docs.first.id;
    });
  }

  Map<String, dynamic>? get dataKostum {
    for (final d in kostum) {
      if (d.id == kostumId) return d.data();
    }
    return null;
  }

  int get sisa {
    final x = dataKostum;
    if (x == null || kembali.isBefore(sewa)) return 0;
    if (x['status'] == 'dalam pencucian') return 0;
    final stok = (x['stok'] as num?)?.toInt() ?? 1;
    return sisaStok(
        stok, sewa, kembali, pesanan.where((p) => p.idKostum == kostumId).toList());
  }

  double get total => hitungTotalSewa(
      (dataKostum?['hargaSewa'] as num?) ?? 0, jumlah, sewa, kembali);

  Future<void> _pilihTanggal(bool mulai) async {
    final hasil = await showDatePicker(
      context: context,
      initialDate: mulai ? sewa : kembali,
      firstDate: mulai ? _hariIni() : sewa.add(const Duration(days: 1)),
      lastDate: _hariIni().add(const Duration(days: 730)),
    );
    if (hasil == null) return;
    setState(() {
      if (mulai) {
        sewa = hasil;
        if (!kembali.isAfter(hasil)) kembali = hasil.add(const Duration(days: 1));
      } else {
        kembali = hasil;
      }
      _sesuaikanJumlah();
    });
  }

  void _sesuaikanJumlah() {
    final s = sisa;
    if (jumlah > s) jumlah = s < 1 ? 1 : s;
  }

  void _pesan(String teks) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));

  Future<void> _simpan() async {
    if (kostumId == null || namaC.text.trim().isEmpty || kontakC.text.trim().isEmpty) {
      _pesan('Lengkapi nama, no. WhatsApp, dan kostum');
      return;
    }
    if (validasiKontak(kontakC.text) != null) {
      _pesan('No. WhatsApp tidak valid');
      return;
    }
    if (kembali.isBefore(sewa)) {
      _pesan('Tanggal kembali tidak boleh sebelum tanggal sewa');
      return;
    }
    setState(() => menyimpan = true);
    try {
      final terbaru = await FirebaseFirestore.instance
          .collection('bookings')
          .where('idKostum', isEqualTo: kostumId)
          .get();
      pesanan = [
        ...pesanan.where((p) => p.idKostum != kostumId),
        ...terbaru.docs.map(_pesananDari),
      ];
      final sisaTerbaru = sisa;
      if (jumlah > sisaTerbaru) {
        _pesan(sisaTerbaru == 0
            ? 'Jadwal bentrok: kostum habis pada tanggal tersebut'
            : 'Stok tidak cukup. Sisa untuk tanggal ini: $sisaTerbaru');
        return;
      }
      final ref = await FirebaseFirestore.instance.collection('bookings').add({
        'idKostum': kostumId,
        'namaPelanggan': namaC.text.trim(),
        'kontak': kontakC.text.trim(),
        'tanggalSewa': Timestamp.fromDate(sewa),
        'tanggalKembali': Timestamp.fromDate(kembali),
        'jumlah': jumlah,
        'total': total,
        'status': 'sudahDibooking',
        'dibuatPada': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 44),
          title: const Text('Pesanan tersimpan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailBaris('No. pesanan', ref.id),
              _detailBaris('Kostum', '${dataKostum?['nama'] ?? 'Kostum'} × $jumlah'),
              _detailBaris('Total', _rupiah(total)),
              _detailBaris('DP minimum', _rupiah(hitungDPMinimum(total))),
            ],
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) _pesan('Gagal menyimpan pesanan: $e');
    } finally {
      if (mounted) setState(() => menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = sisa;
    return Scaffold(
      appBar: AppBar(title: const Text('Catat Pesanan Manual')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey(kostum.length),
            initialValue: kostumId,
            decoration: const InputDecoration(labelText: 'Kostum'),
            items: kostum
                .map((d) => DropdownMenuItem(
                      value: d.id,
                      child: Text(d.data()['nama'] ?? 'Kostum'),
                    ))
                .toList(),
            onChanged: (v) => setState(() {
              kostumId = v;
              _sesuaikanJumlah();
            }),
          ),
          const SizedBox(height: 12),
          TextField(controller: namaC, decoration: const InputDecoration(labelText: 'Nama pelanggan')),
          const SizedBox(height: 12),
          TextField(
            controller: kontakC,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
                labelText: 'No. WhatsApp', hintText: 'Contoh: 081234567890'),
          ),
          const SizedBox(height: 12),
          ListTile(
            title: Text('Tanggal sewa: ${_fmt(sewa)}'),
            trailing: const Icon(Icons.calendar_today),
            onTap: () => _pilihTanggal(true),
          ),
          ListTile(
            title: Text(
                'Tanggal kembali: ${_fmt(kembali)} (${lamaSewaHari(sewa, kembali)} hari)'),
            trailing: const Icon(Icons.calendar_today),
            onTap: () => _pilihTanggal(false),
          ),
          const SizedBox(height: 8),
          Card(
            color: s > 0 ? Colors.green.shade50 : Colors.red.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s > 0 ? 'Sisa stok: $s' : 'Kostum habis / jadwal bentrok',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('Total ${_rupiah(total)}',
                            style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: jumlah > 1 ? () => setState(() => jumlah--) : null,
                  ),
                  Text('$jumlah',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: jumlah < s ? () => setState(() => jumlah++) : null,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE91E8C)),
            onPressed: menyimpan || s == 0 ? null : _simpan,
            child: Text(menyimpan ? 'MENYIMPAN...' : 'SIMPAN PESANAN'),
          ),
        ],
      ),
    );
  }
}

class HalamanPesanan extends StatefulWidget {
  const HalamanPesanan({
    super.key,
    required this.pemilik,
    required this.bolehHapus,
    required this.refresh,
  });

  final bool pemilik;
  final bool bolehHapus;
  final int refresh;

  @override
  State<HalamanPesanan> createState() => _HalamanPesananState();
}

class _HalamanPesananState extends State<HalamanPesanan> {
  final cariC = TextEditingController();
  Map<String, String> namaKostum = {};

  @override
  void initState() {
    super.initState();
    _muatNamaKostum();
  }

  @override
  void didUpdateWidget(covariant HalamanPesanan oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refresh != widget.refresh) _muatNamaKostum();
  }

  Future<void> _muatNamaKostum() async {
    final docs = await _dokumen('costumes');
    if (!mounted) return;
    setState(() => namaKostum = {
          for (final d in docs) d.id: d.data()['nama'] as String? ?? d.id,
        });
  }

  Future<void> _hapusPesanan(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> d,
  ) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus pesanan?'),
        content: Text(
          'Pesanan ${d.data()['namaPelanggan'] ?? d.id} akan dihapus. Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true) return;

    final kondisi = await FirebaseFirestore.instance
        .collection('conditions')
        .where('bookingId', isEqualTo: d.id)
        .get();
    for (final c in kondisi.docs) {
      await c.reference.delete();
    }
    await d.reference.delete();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pesanan dihapus')),
      );
    }
  }

  Future<void> _verifikasiDP(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> d,
  ) async {
    final p = _pesananDari(d);
    final c = TextEditingController(text: hitungDPMinimum(p.total).toStringAsFixed(0));
    final jumlah = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verifikasi DP diterima'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Jumlah DP (Rp)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              double.tryParse(c.text.replaceAll(RegExp(r'[^0-9.]'), '')),
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (jumlah == null) return;
    if (!verifikasiDP(p, jumlah, DateTime.now())) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('DP belum mencapai 30%')),
        );
      }
      return;
    }
    await d.reference.update({
      'status': 'disewa',
      'dpDibayar': jumlah,
      'dpDiverifikasiPada': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _catatPelunasan(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> d,
  ) async {
    final p = _pesananDari(d);
    final c = TextEditingController(text: p.sisaPembayaran.toStringAsFixed(0));
    final jumlah = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catat Pelunasan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Sisa pembayaran: ${p.sisaPembayaran.toStringAsFixed(0)}'),
            TextField(
              controller: c,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Jumlah pelunasan (Rp)'),
            ),
            const SizedBox(height: 8),
            const Text('Pelunasan dicatat saat kostum diambil.'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              double.tryParse(c.text.replaceAll(RegExp(r'[^0-9.]'), '')),
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (jumlah == null) return;
    if (!catatPelunasan(p, jumlah, DateTime.now())) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pelunasan belum mencukupi')),
        );
      }
      return;
    }
    await d.reference.update({
      'jumlahPelunasan': jumlah,
      'tanggalPelunasan': FieldValue.serverTimestamp(),
      'lunas': true,
    });
  }

  String _statusLabel(Pesanan p) {
    if (p.lunas) return 'Lunas • ${p.status == StatusPesanan.disewa ? "Disewa" : "Sudah di-booking"}';
    return teksStatusPesanan(p);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: cariC,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Cari nama pelanggan atau tanggal',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
            key: ValueKey(widget.refresh),
            future: _dokumen('bookings'),
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final aktif =
                  snap.data!.where((d) => pesananAktif(_pesananDari(d))).toList()
                    ..sort((a, b) =>
                        _pesananDari(b).dibuatPada.compareTo(_pesananDari(a).dibuatPada));
              final semua = aktif.map(_pesananDari).toList();
              final hasil = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
              for (final d in aktif) {
                if (cocokCariPesanan(_pesananDari(d), cariC.text)) hasil.add(d);
              }
              if (hasil.isEmpty) {
                return Center(
                  child: Text(semua.isEmpty
                      ? 'Belum ada pesanan aktif.\nPesanan selesai/dibatalkan ada di Beranda → Riwayat Pesanan.'
                      : 'Pesanan tidak ditemukan',
                      textAlign: TextAlign.center),
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: hasil.map((d) {
                  final p = _pesananDari(d);
                  Widget? aksi;
                  if (widget.pemilik) {
                    if (p.status == StatusPesanan.sudahDibooking) {
                      aksi = FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFE91E8C),
                        ),
                        onPressed: () => _verifikasiDP(context, d),
                        child: const Text('Verifikasi DP'),
                      );
                    } else if (!p.lunas) {
                      aksi = FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFE91E8C),
                        ),
                        onPressed: () => _catatPelunasan(context, d),
                        child: const Text('Catat Pelunasan'),
                      );
                    }
                  }
                  return Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: ListTile(
                      title: Text('${p.namaPelanggan} • ${_fmt(p.tanggalSewa)}'),
                      subtitle: Text(
                        '${namaKostum[p.idKostum] ?? p.idKostum} × ${p.jumlah} • ${_statusLabel(p)}\n'
                        'DP minimum ${hitungDPMinimum(p.total).toStringAsFixed(0)}'
                        '${p.lunas ? "" : " • Sisa ${p.sisaPembayaran.toStringAsFixed(0)}"}',
                      ),
                      isThreeLine: true,
                      onTap: () async {
                        if (await tampilkanDetailPesanan(context, p,
                                tampilkanLokasi: true) &&
                            mounted) {
                          setState(() {});
                        }
                      },
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ?aksi,
                          if (widget.bolehHapus)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              tooltip: 'Hapus pesanan',
                              onPressed: () => _hapusPesanan(context, d),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ],
    );
  }
}

class HalamanKostum extends StatefulWidget {
  const HalamanKostum({
    super.key,
    required this.pemilik,
    required this.refresh,
  });

  final bool pemilik;
  final int refresh;

  @override
  State<HalamanKostum> createState() => _HalamanKostumState();
}

class _HalamanKostumState extends State<HalamanKostum> {
  int muatUlang = 0;

  Future<void> _bukaForm(
    BuildContext context, [
    QueryDocumentSnapshot<Map<String, dynamic>>? doc,
  ]) async {
    final berubah = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => FormKostum(doc: doc)),
    );
    if (berubah == true && mounted) setState(() => muatUlang++);
  }
  Future<void> _ubahStatusSaja(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final x = doc.data();
    StatusKostum status = statusKostumDariTeks(x['status']) ?? StatusKostum.tersedia;

    final simpan = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Ubah Status Kostum'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kostum: ${x['nama'] ?? '-'}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              DropdownButtonFormField<StatusKostum>(
                initialValue: status,
                decoration: const InputDecoration(labelText: 'Status Ketersediaan'),
                items: StatusKostum.values
                    .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(teksStatusKostum(s)),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialog(() => status = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (simpan != true) return;
    await doc.reference.update({
      'status': teksStatusKostum(status),
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Status kostum diperbarui')),
      );
      setState(() => muatUlang++);
    }
  }

  Future<void> _hapus(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final pesanan = await FirebaseFirestore.instance
        .collection('bookings')
        .where('idKostum', isEqualTo: doc.id)
        .limit(1)
        .get();
    if (!context.mounted) return;
    if (!bolehHapusKostum(pesanan.docs.length)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kostum tidak bisa dihapus karena masih ada pesanan'),
        ),
      );
      return;
    }

    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kostum?'),
        content: Text(
          '${doc.data()['nama'] ?? 'Kostum'} akan dihapus. Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true) return;

    final fotoUrl = doc.data()['fotoUrl'] as String? ?? '';
    if (fotoUrl.isNotEmpty) await _hapusFoto(fotoUrl);
    await doc.reference.delete();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kostum dihapus')),
      );
      setState(() => muatUlang++);
    }
  }

  Widget _kartu(BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final x = d.data();
    final status = statusKostumDariTeks(x['status']) ?? StatusKostum.tersedia;
    final warnaStatus = switch (status) {
      StatusKostum.tersedia => Colors.green.shade600,
      StatusKostum.disewa => Colors.pink.shade400,
      StatusKostum.dalamPencucian => Colors.blueGrey,
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: widget.pemilik ? () => _bukaForm(context, d) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _gambarKostum(x['fotoUrl'] as String?,
                      width: double.infinity, height: double.infinity, radius: 0),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: warnaStatus,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(teksStatusKostum(status),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  if (widget.pemilik)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: PopupMenuButton<String>(
                        icon: const CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.more_vert, size: 18, color: Colors.black87),
                        ),
                        onSelected: (v) {
                          if (v == 'ubah') _bukaForm(context, d);
                          if (v == 'hapus') _hapus(context, d);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'ubah', child: Text('Ubah data & foto')),
                          PopupMenuItem(value: 'hapus', child: Text('Hapus kostum')),
                        ],
                      ),
                    )
                  else
                    Positioned(
                      top: 2,
                      right: 2,
                      child: IconButton(
                        icon: const CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.edit_note, size: 18, color: Color(0xFFE91E8C)),
                        ),
                        tooltip: 'Ubah status ketersediaan',
                        onPressed: () => _ubahStatusSaja(context, d),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(x['nama'] ?? 'Kostum',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(_rupiah(x['hargaSewa'] as num?),
                      style: const TextStyle(
                          color: Color(0xFFE91E8C), fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text('Stok ${x['stok'] ?? 0} • ${x['lokasi'] ?? '-'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: widget.pemilik
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFFE91E8C),
              foregroundColor: Colors.white,
              onPressed: () => _bukaForm(context),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Kostum'),
            )
          : null,
      body: FutureBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        key: ValueKey('${widget.refresh}-$muatUlang'),
        future: _dokumen('costumes'),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.checkroom, size: 56, color: Color(0xFFE91E8C)),
                  const Text('Belum ada kostum'),
                  const SizedBox(height: 8),
                  if (widget.pemilik)
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE91E8C)),
                      onPressed: () => _bukaForm(context),
                      child: const Text('Tambah Kostum'),
                    ),
                ],
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: snap.data!.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.66,
            ),
            itemBuilder: (context, i) => _kartu(context, snap.data![i]),
          );
        },
      ),
    );
  }
}

class FormKostum extends StatefulWidget {
  const FormKostum({super.key, this.doc});

  final QueryDocumentSnapshot<Map<String, dynamic>>? doc;

  @override
  State<FormKostum> createState() => _FormKostumState();
}

class _FormKostumState extends State<FormKostum> {
  final formKey = GlobalKey<FormState>();
  late final Map<String, dynamic> x = widget.doc?.data() ?? {};
  late final namaC = TextEditingController(text: x['nama'] ?? '');
  late final kategoriC = TextEditingController(text: x['kategori'] ?? '');
  late final hargaC = TextEditingController(
    text: (x['hargaSewa'] as num?)?.toDouble().toStringAsFixed(0) ?? '',
  );
  late final stokC = TextEditingController(text: (x['stok'] ?? 1).toString());
  late final deskripsiC = TextEditingController(text: x['deskripsi'] ?? '');
  late final aksesorisC =
      TextEditingController(text: (x['aksesoris'] as List?)?.join(', ') ?? '');
  late final lokasiC = TextEditingController(text: x['lokasi'] ?? '');
  late final String fotoLama = x['fotoUrl'] as String? ?? '';
  late StatusKostum status = statusKostumDariTeks(x['status']) ?? StatusKostum.tersedia;
  String? fotoPath;
  bool menyimpan = false;

  bool get ubah => widget.doc != null;

  Future<void> _gantiFoto() async {
    final path = await _pilihFoto(context);
    if (path != null) setState(() => fotoPath = path);
  }

  Future<void> _simpan() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => menyimpan = true);
    final data = <String, dynamic>{
      'nama': namaC.text.trim(),
      'kategori': kategoriC.text.trim(),
      'hargaSewa': double.tryParse(hargaC.text.trim()) ?? 0,
      'stok': int.tryParse(stokC.text.trim()) ?? 1,
      'deskripsi': deskripsiC.text.trim(),
      'aksesoris': aksesorisC.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList(),
      'lokasi': lokasiC.text.trim(),
      'status': teksStatusKostum(status),
    };
    try {
      if (fotoPath != null) {
        data['fotoUrl'] = await _fotoKeDataUri(fotoPath!);
      }
      final ref = ubah
          ? widget.doc!.reference
          : FirebaseFirestore.instance.collection('costumes').doc();
      if (ubah) {
        await ref.update(data);
      } else {
        await ref.set({'fotoUrl': '', ...data});
      }
      if (fotoPath != null && fotoLama.isNotEmpty) await _hapusFoto(fotoLama);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ubah ? 'Data kostum diperbarui' : 'Kostum ditambahkan')),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    } finally {
      if (mounted) setState(() => menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final foto = fotoPath != null
        ? Image.file(File(fotoPath!), fit: BoxFit.cover)
        : fotoLama.isNotEmpty
            ? _gambarKostum(fotoLama,
                width: double.infinity, height: double.infinity, radius: 0)
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.add_a_photo_outlined, size: 48, color: Color(0xFFE91E8C)),
                  SizedBox(height: 8),
                  Text('Ketuk untuk menambah foto produk',
                      style: TextStyle(color: Color(0xFFE91E8C))),
                ],
              );

    String? wajib(String? v) =>
        (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null;
    String? angka(String? v) {
      final n = num.tryParse(v?.trim() ?? '');
      if (n == null) return 'Masukkan angka';
      if (n < 0) return 'Tidak boleh negatif';
      return null;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(ubah ? 'Ubah Kostum' : 'Tambah Kostum'),
        backgroundColor: const Color(0xFFE91E8C),
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GestureDetector(
              onTap: menyimpan ? null : _gantiFoto,
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCE4F1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFF48FB1)),
                  ),
                  child: foto,
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: menyimpan ? null : _gantiFoto,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(fotoPath == null && fotoLama.isEmpty
                  ? 'Tambah Foto Produk'
                  : 'Ganti Foto Produk'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: namaC,
              decoration: const InputDecoration(labelText: 'Nama kostum'),
              validator: wajib,
            ),
            TextFormField(
              controller: kategoriC,
              decoration: const InputDecoration(
                  labelText: 'Kategori', hintText: 'Contoh: Tari Tradisional'),
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: hargaC,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Harga sewa per hari', prefixText: 'Rp '),
                    validator: angka,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: stokC,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Jumlah stok'),
                    validator: angka,
                  ),
                ),
              ],
            ),
            TextFormField(
              controller: deskripsiC,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Deskripsi produk',
                hintText: 'Bahan, ukuran, warna, cocok untuk acara apa',
                alignLabelWithHint: true,
              ),
            ),
            TextFormField(
              controller: aksesorisC,
              decoration: const InputDecoration(labelText: 'Aksesoris (pisah koma)'),
            ),
            TextFormField(
              controller: lokasiC,
              decoration: const InputDecoration(labelText: 'Lokasi penyimpanan'),
            ),
            if (ubah) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<StatusKostum>(
                initialValue: status,
                decoration: const InputDecoration(labelText: 'Status ketersediaan'),
                items: StatusKostum.values
                    .map((s) => DropdownMenuItem(value: s, child: Text(teksStatusKostum(s))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => status = v);
                },
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE91E8C),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: menyimpan ? null : _simpan,
              child: menyimpan
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('SIMPAN'),
            ),
          ],
        ),
      ),
    );
  }
}

class HalamanKatalog extends StatefulWidget {
  const HalamanKatalog({
    super.key,
    required this.uid,
    required this.refresh,
  });

  final String uid;
  final int refresh;

  @override
  State<HalamanKatalog> createState() => _HalamanKatalogState();
}

class _HalamanKatalogState extends State<HalamanKatalog> {
  DateTime tanggal = _hariIni().add(const Duration(days: 3));
  final cariC = TextEditingController();
  String kategori = 'Semua';
  int muatUlang = 0;

  @override
  void dispose() {
    cariC.dispose();
    super.dispose();
  }

  Future<void> _bukaDetail(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    List<Pesanan> pesanan,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HalamanDetailKostum(
          uid: widget.uid,
          doc: doc,
          pesanan: pesanan,
          tanggalAwal: tanggal,
        ),
      ),
    );
    if (mounted) setState(() => muatUlang++);
  }

  Widget _kartu(
    QueryDocumentSnapshot<Map<String, dynamic>> d,
    List<Pesanan> pesananKostum,
  ) {
    final x = d.data();
    final stok = (x['stok'] as num?)?.toInt() ?? 1;
    final dicuci = x['status'] == 'dalam pencucian';
    final sisa = dicuci
        ? 0
        : sisaStok(stok, tanggal, tanggal, pesananKostum);
    final label = dicuci ? 'Dicuci' : (sisa > 0 ? 'Sisa $sisa' : 'Habis');
    final warna = sisa > 0 ? Colors.green.shade600 : Colors.grey.shade600;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () => _bukaDetail(d, pesananKostum),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _gambarKostum(x['fotoUrl'] as String?,
                      width: double.infinity, height: double.infinity, radius: 0),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: warna,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(label,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(x['nama'] ?? 'Kostum',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(x['kategori'] ?? '-',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  const SizedBox(height: 4),
                  Text(_rupiah(x['hargaSewa'] as num?),
                      style: const TextStyle(
                          color: Color(0xFFE91E8C),
                          fontWeight: FontWeight.bold,
                          fontSize: 14)),
                  const Text('per hari',
                      style: TextStyle(fontSize: 10, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
      key: ValueKey('${widget.refresh}-$muatUlang'),
      future: _dokumen('costumes'),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return FutureBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
          key: ValueKey('b-${widget.refresh}-$muatUlang'),
          future: _dokumen('bookings'),
          builder: (context, bookSnap) {
            final pesanan = (bookSnap.data ?? []).map(_pesananDari).toList();
            final semuaKategori = <String>{
              'Semua',
              for (final d in snap.data!)
                if ((d.data()['kategori'] as String? ?? '').trim().isNotEmpty)
                  (d.data()['kategori'] as String).trim(),
            }.toList();
            final kunci = cariC.text.trim().toLowerCase();
            final tampil = snap.data!.where((d) {
              final x = d.data();
              final nama = (x['nama'] as String? ?? '').toLowerCase();
              final kat = (x['kategori'] as String? ?? '').trim();
              if (kunci.isNotEmpty && !nama.contains(kunci)) return false;
              if (kategori != 'Semua' && kat != kategori) return false;
              return true;
            }).toList();

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: cariC,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari kostum...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    leading: const Icon(Icons.calendar_month, color: Color(0xFFE91E8C)),
                    title: const Text('Rencana tanggal sewa',
                        style: TextStyle(fontSize: 13)),
                    subtitle: Text(
                      _fmt(tanggal),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final hasil = await showDatePicker(
                          context: context,
                          initialDate: tanggal,
                          firstDate: _hariIni(),
                          lastDate: _hariIni().add(const Duration(days: 365)),
                        );
                        if (hasil != null) setState(() => tanggal = hasil);
                      },
                      child: const Text('Ubah'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: semuaKategori
                        .map((k) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(k),
                                selected: kategori == k,
                                selectedColor: const Color(0xFFFCE4F1),
                                onSelected: (_) => setState(() => kategori = k),
                              ),
                            ))
                        .toList(),
                  ),
                ),
                const SizedBox(height: 12),
                if (tampil.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.checkroom, size: 48, color: Colors.grey),
                          SizedBox(height: 8),
                          Text('Kostum tidak ditemukan'),
                        ],
                      ),
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: tampil.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.6,
                    ),
                    itemBuilder: (context, i) {
                      final d = tampil[i];
                      return _kartu(
                          d, pesanan.where((p) => p.idKostum == d.id).toList());
                    },
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class HalamanDetailKostum extends StatefulWidget {
  const HalamanDetailKostum({
    super.key,
    required this.uid,
    required this.doc,
    required this.pesanan,
    required this.tanggalAwal,
  });

  final String uid;
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final List<Pesanan> pesanan;
  final DateTime tanggalAwal;

  @override
  State<HalamanDetailKostum> createState() => _HalamanDetailKostumState();
}

class _HalamanDetailKostumState extends State<HalamanDetailKostum> {
  late DateTime tanggal = widget.tanggalAwal;
  int jumlah = 1;
  bool menyimpan = false;
  String namaProfil = '';
  String kontakProfil = '';
  List<String> ketentuan = ketentuanSewaDefault;

  Map<String, dynamic> get x => widget.doc.data();
  double get harga => (x['hargaSewa'] as num?)?.toDouble() ?? 0;
  late DateTime kembali = tanggal.add(const Duration(days: 1));
  int get hari => lamaSewaHari(tanggal, kembali);
  double get total => hitungTotalSewa(harga, jumlah, tanggal, kembali);
  int get sisa {
    if (x['status'] == 'dalam pencucian') return 0;
    final stok = (x['stok'] as num?)?.toInt() ?? 1;
    return sisaStok(stok, tanggal, kembali, widget.pesanan);
  }

  @override
  void initState() {
    super.initState();
    FirebaseFirestore.instance.collection('users').doc(widget.uid).get().then((d) {
      if (!mounted) return;
      setState(() {
        namaProfil = d.data()?['nama'] as String? ?? '';
        kontakProfil = d.data()?['kontak'] as String? ?? '';
      });
    }).catchError((_) {});
    ambilKetentuanSewa().then((poin) {
      if (mounted) setState(() => ketentuan = poin);
    });
  }

  Future<void> _ubahTanggal(bool mulai) async {
    final hasil = await showDatePicker(
      context: context,
      initialDate: mulai ? tanggal : kembali,
      firstDate: mulai ? _hariIni() : tanggal.add(const Duration(days: 1)),
      lastDate: _hariIni().add(const Duration(days: 730)),
    );
    if (hasil == null) return;
    setState(() {
      if (mulai) {
        tanggal = hasil;
        if (!kembali.isAfter(hasil)) kembali = hasil.add(const Duration(days: 1));
      } else {
        kembali = hasil;
      }
      if (jumlah > sisa) jumlah = sisa < 1 ? 1 : sisa;
    });
  }

  Future<void> _sewa() async {
    final namaC = TextEditingController(text: namaProfil);
    final kontakC = TextEditingController(text: kontakProfil);
    final formKey = GlobalKey<FormState>();
    final total = this.total;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Data Penyewa',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextFormField(
                controller: namaC,
                decoration: const InputDecoration(
                    labelText: 'Nama penyewa', prefixIcon: Icon(Icons.person_outline)),
                validator: (v) => validasiNama(v ?? ''),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: kontakC,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'Nomor WhatsApp', prefixIcon: Icon(Icons.phone_outlined)),
                validator: (v) => validasiKontak(v ?? ''),
              ),
              const SizedBox(height: 16),
              _detailBaris('Kostum', '${x['nama'] ?? 'Kostum'} × $jumlah'),
              _detailBaris('Tanggal', '${_fmt(tanggal)} - ${_fmt(kembali)}'),
              _detailBaris('Lama sewa', '$hari hari × ${_rupiah(harga)}'),
              _detailBaris('Total', _rupiah(total)),
              _detailBaris('DP minimum (30%)', _rupiah(hitungDPMinimum(total))),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE91E8C),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () {
                  if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: const Text('Konfirmasi Pesanan'),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => menyimpan = true);
    try {
      final terbaru = await FirebaseFirestore.instance
          .collection('bookings')
          .where('idKostum', isEqualTo: widget.doc.id)
          .get();
      final stok = (x['stok'] as num?)?.toInt() ?? 1;
      final sisaTerbaru =
          sisaStok(stok, tanggal, kembali, terbaru.docs.map(_pesananDari).toList());
      if (jumlah > sisaTerbaru) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Stok tidak cukup. Sisa untuk tanggal ini: $sisaTerbaru')));
        }
        return;
      }
      final ref = await FirebaseFirestore.instance.collection('bookings').add({
        'pelangganId': widget.uid,
        'idKostum': widget.doc.id,
        'namaPelanggan': namaC.text.trim(),
        'kontak': kontakC.text.trim(),
        'tanggalSewa': Timestamp.fromDate(tanggal),
        'tanggalKembali': Timestamp.fromDate(kembali),
        'jumlah': jumlah,
        'total': total,
        'status': 'sudahDibooking',
        'dibuatPada': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 48),
          title: const Text('Pesanan Berhasil Dibuat'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailBaris('No. pesanan', ref.id),
                _detailBaris('Kostum', '${x['nama'] ?? 'Kostum'} × $jumlah'),
                _detailBaris('Tanggal sewa', _fmt(tanggal)),
                _detailBaris('Tanggal kembali', _fmt(kembali)),
                _detailBaris('Lama sewa', '$hari hari'),
                _detailBaris('Total', _rupiah(total)),
                _detailBaris('DP minimum', _rupiah(hitungDPMinimum(total))),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCE4F1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Langkah berikutnya: bayar DP minimal ${_rupiah(hitungDPMinimum(total))} '
                    'ke Sanggar Dinisha dan sebutkan nomor pesanan di atas. '
                    'Pesanan dikonfirmasi setelah DP diverifikasi Pemilik.',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Nanti')),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
              onPressed: () {
                Navigator.pop(ctx);
                bukaTautan(
                  context,
                  tautanWhatsApp(pesanKonfirmasiPesanan(
                    noPesanan: ref.id,
                    kostum: '${x['nama'] ?? 'Kostum'} × $jumlah',
                    tanggalSewa: _fmt(tanggal),
                    tanggalKembali: '${_fmt(kembali)} ($hari hari)',
                    total: _rupiah(total),
                    dpMinimum: _rupiah(hitungDPMinimum(total)),
                  )),
                );
              },
              icon: const Icon(Icons.chat),
              label: const Text('Konfirmasi via WhatsApp'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal membuat pesanan: $e')));
      }
    } finally {
      if (mounted) setState(() => menyimpan = false);
    }
  }

  Widget _judulBagian(String teks) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(teks,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    final aksesoris = (x['aksesoris'] as List?)?.whereType<String>().toList() ?? [];
    final deskripsi = (x['deskripsi'] as String? ?? '').trim();
    final stokSisa = sisa;
    final bisaSewa = stokSisa > 0 && !menyimpan;
    final stokTotal = (x['stok'] as num?)?.toInt() ?? 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Kostum'),
        backgroundColor: const Color(0xFFE91E8C),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: _gambarKostum(x['fotoUrl'] as String?,
                width: double.infinity, height: double.infinity, radius: 0),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_rupiah(harga),
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFE91E8C))),
                const Text('per hari',
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 8),
                Text(x['nama'] ?? 'Kostum',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    if ((x['kategori'] as String? ?? '').isNotEmpty)
                      Chip(label: Text(x['kategori'])),
                    Chip(
                      label: Text(x['status'] == 'dalam pencucian'
                          ? 'Sedang dicuci'
                          : stokSisa > 0
                              ? 'Tersedia $stokSisa dari $stokTotal'
                              : 'Habis di tanggal ini'),
                      backgroundColor:
                          stokSisa > 0 ? Colors.green.shade100 : Colors.grey.shade300,
                    ),
                  ],
                ),
                _judulBagian('Tanggal Sewa'),
                Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.event, color: Color(0xFFE91E8C)),
                        title: const Text('Tanggal sewa', style: TextStyle(fontSize: 12)),
                        subtitle: Text(_fmt(tanggal),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        trailing: TextButton(
                            onPressed: () => _ubahTanggal(true), child: const Text('Ubah')),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading:
                            const Icon(Icons.event_available, color: Color(0xFFE91E8C)),
                        title: const Text('Tanggal kembali', style: TextStyle(fontSize: 12)),
                        subtitle: Text('${_fmt(kembali)} • $hari hari',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        trailing: TextButton(
                            onPressed: () => _ubahTanggal(false), child: const Text('Ubah')),
                      ),
                    ],
                  ),
                ),
                _judulBagian('Deskripsi'),
                Text(deskripsi.isEmpty ? 'Belum ada deskripsi untuk kostum ini.' : deskripsi,
                    style: const TextStyle(height: 1.5)),
                _judulBagian('Kelengkapan Aksesoris'),
                if (aksesoris.isEmpty)
                  const Text('-')
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: aksesoris
                        .map((a) => Chip(
                              avatar: const Icon(Icons.check, size: 16),
                              label: Text(a),
                            ))
                        .toList(),
                  ),
                _judulBagian('Ketentuan Sewa'),
                ...ketentuan.map((t) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, size: 16, color: Color(0xFFE91E8C)),
                          const SizedBox(width: 8),
                          Expanded(child: Text(t, style: const TextStyle(fontSize: 13))),
                        ],
                      ),
                    )),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6)],
          ),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: jumlah > 1 ? () => setState(() => jumlah--) : null,
                    ),
                    Text('$jumlah',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed:
                          jumlah < stokSisa ? () => setState(() => jumlah++) : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE91E8C),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: bisaSewa ? _sewa : null,
                  child: menyimpan
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(stokSisa > 0 ? 'Sewa Sekarang' : 'Stok Habis'),
                            if (stokSisa > 0)
                              Text('${_rupiah(total)} • $hari hari',
                                  style: const TextStyle(fontSize: 11)),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HalamanRiwayat extends StatefulWidget {
  const HalamanRiwayat({
    super.key,
    required this.uid,
    required this.refresh,
  });

  final String uid;
  final int refresh;

  @override
  State<HalamanRiwayat> createState() => _HalamanRiwayatState();
}

class _HalamanRiwayatState extends State<HalamanRiwayat> {
  late Future<List<List<QueryDocumentSnapshot<Map<String, dynamic>>>>> _data = _muat();

  Future<List<List<QueryDocumentSnapshot<Map<String, dynamic>>>>> _muat() => Future.wait([
        FirebaseFirestore.instance
            .collection('bookings')
            .where('pelangganId', isEqualTo: widget.uid)
            .get()
            .then((s) => s.docs),
        _dokumen('costumes').catchError(
            (Object _) => <QueryDocumentSnapshot<Map<String, dynamic>>>[]),
      ]).timeout(const Duration(seconds: 20));

  void _muatUlang() => setState(() => _data = _muat());

  @override
  void didUpdateWidget(HalamanRiwayat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refresh != widget.refresh || oldWidget.uid != widget.uid) {
      _data = _muat();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<List<QueryDocumentSnapshot<Map<String, dynamic>>>>>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) return _gagalMuat(snap.error, _muatUlang);
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final kostum = {for (final d in snap.data![1]) d.id: d.data()};
        final milik = snap.data![0].map(_pesananDari).toList()
          ..sort((a, b) => b.dibuatPada.compareTo(a.dibuatPada));

        final header = Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFE91E8C), Color(0xFFF48FB1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Icon(Icons.history, color: Colors.white, size: 30),
              SizedBox(height: 8),
              Text('Riwayat Penyewaan',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold)),
              SizedBox(height: 4),
              Text('Pesanan yang pernah kamu buat',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        );

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            header,
            const SizedBox(height: 18),
            if (milik.isEmpty)
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: const [
                      Icon(Icons.receipt_long, size: 48, color: Colors.grey),
                      SizedBox(height: 8),
                      Text('Belum ada riwayat penyewaan'),
                      SizedBox(height: 4),
                      Text('Pesan kostum dari tab Katalog',
                          style: TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
              ),
            ...milik.map((p) => Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () async {
                      if (await tampilkanDetailPesanan(context, p,
                              tampilkanLokasi: false) &&
                          mounted) {
                        _muatUlang();
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _gambarKostum(kostum[p.idKostum]?['fotoUrl'] as String?,
                                  width: 52, height: 52),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${kostum[p.idKostum]?['nama'] ?? 'Kostum ${p.idKostum}'} × ${p.jumlah}',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              Chip(
                                label: Text(teksStatusPesanan(p)),
                                backgroundColor: _warnaStatus(p),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Sewa ${_fmt(p.tanggalSewa)} • Kembali ${_fmt(p.tanggalKembali)}'),
                          const SizedBox(height: 4),
                          Text('Total ${_rupiah(p.total)}'
                              '${p.lunas ? "" : " • Sisa ${_rupiah(p.sisaPembayaran)}"}'),
                          const SizedBox(height: 6),
                          const Text('Ketuk untuk melihat detail',
                              style: TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                  ),
                )),
          ],
        );
      },
    );
  }
}

class HalamanProfil extends StatefulWidget {
  const HalamanProfil({super.key, required this.uid, required this.email, required this.role});

  final String uid;
  final String email;
  final String role;

  @override
  State<HalamanProfil> createState() => _HalamanProfilState();
}

class _HalamanProfilState extends State<HalamanProfil> {
  String? fotoUrl;
  bool kerja = false;

  @override
  void initState() {
    super.initState();
    _muatFoto();
  }

  Future<void> _muatFoto() async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(widget.uid).get();
    if (mounted) setState(() => fotoUrl = doc.data()?['fotoUrl'] as String?);
  }

  Future<void> _gantiFoto() async {
    final path = await _pilihFoto(context);
    if (path == null) return;

    setState(() => kerja = true);
    try {
      final url = await _fotoKeDataUri(path);
      await FirebaseFirestore.instance.collection('users').doc(widget.uid).update({'fotoUrl': url});
      setState(() => fotoUrl = url);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    } finally {
      if (mounted) setState(() => kerja = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final namaRole = switch (widget.role) {
      'pemilik' => 'Pemilik / Admin',
      'asisten' => 'Asisten Administrasi',
      _ => 'Pelanggan',
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFE91E8C), Color(0xFFF48FB1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              GestureDetector(
                onTap: kerja ? null : _gantiFoto,
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: Colors.white,
                      backgroundImage: fotoUrl != null && fotoUrl!.startsWith('data:image') 
                          ? MemoryImage(_bytesDataUri(fotoUrl!)!)
                          : (fotoUrl != null ? NetworkImage(fotoUrl!) : null),
                      child: fotoUrl == null
                          ? const Icon(Icons.person, size: 38, color: Color(0xFFE91E8C))
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle),
                        child: const Icon(Icons.camera_alt,
                            size: 16, color: Color(0xFFE91E8C)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(widget.email,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(namaRole,
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: const ListTile(
            leading: Icon(Icons.info_outline, color: Color(0xFFE91E8C)),
            title: Text('Tentang akun'),
            subtitle: Text(
              'Akun pelanggan, asisten, dan admin dibuat dari halaman awal aplikasi.',
            ),
            isThreeLine: true,
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFE91E8C),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.logout),
          label: const Text('Keluar'),
          onPressed: () => FirebaseAuth.instance.signOut(),
        ),
        const SizedBox(height: 12),
        if (widget.role == 'pemilik' || widget.role == 'asisten') ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE91E8C),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.rule),
            label: const Text('Ubah Ketentuan Sewa'),
            onPressed: () => bukaUbahKetentuan(context),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE91E8C),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.table_chart_outlined),
            label: const Text('Laporan Pesanan (Excel)'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => HalamanLaporan(
                  muatPesanan: () async =>
                      (await _dokumen('bookings')).map(_pesananDari).toList(),
                  muatNamaKostum: () async => {
                    for (final d in await _dokumen('costumes'))
                      d.id: d.data()['nama'] as String? ?? d.id,
                  },
                ),
              ),
            ),
          ),
        ] else ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE91E8C),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.menu_book_outlined),
            label: const Text('Panduan Penggunaan'),
            onPressed: () => bukaTutorial(context),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.support_agent),
            label: const Text('Hubungi Kami'),
            onPressed: () => tampilkanHubungi(context),
          ),
        ],
      ],
    );
  }
}
