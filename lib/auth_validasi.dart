String? validasiEmail(String nilai) {
  final v = nilai.trim();
  if (v.isEmpty) return 'Email wajib diisi';
  if (!v.contains('@') || !v.contains('.')) return 'Format email tidak valid';
  return null;
}

String? validasiNama(String nilai) {
  if (nilai.trim().isEmpty) return 'Nama lengkap wajib diisi';
  return null;
}

String? validasiKontak(String nilai) {
  final v = nilai.replaceAll(RegExp(r'[^0-9]'), '');
  if (v.isEmpty) return 'Nomor telepon wajib diisi';
  if (v.length < 8 || v.length > 15) return 'Nomor telepon tidak valid';
  return null;
}

String? validasiPassword(String nilai) {
  if (nilai.isEmpty) return 'Kata sandi wajib diisi';
  if (nilai.length < 6) return 'Kata sandi minimal 6 karakter';
  return null;
}

String? validasiKonfirmasi(String password, String konfirmasi) {
  if (konfirmasi.isEmpty) return 'Konfirmasi kata sandi wajib diisi';
  if (password != konfirmasi) return 'Kata sandi dan konfirmasi tidak sama';
  return null;
}

String? validasiKodeStaf(String nilai) {
  if (nilai.trim().isEmpty) return 'Kode akses staf wajib diisi';
  return null;
}

String peranDariPortal(String portal) {
  switch (portal) {
    case 'admin':
      return 'pemilik';
    case 'asisten':
      return 'asisten';
    default:
      return 'pelanggan';
  }
}

String labelPortal(String portal) {
  switch (portal) {
    case 'admin':
      return 'Admin';
    case 'asisten':
      return 'Asisten';
    default:
      return 'Pengguna';
  }
}

String labelPeranAkun(String role) {
  switch (role) {
    case 'pemilik':
      return 'Admin';
    case 'asisten':
      return 'Asisten';
    default:
      return 'Pengguna';
  }
}

bool portalSesuaiPeran(String portal, String role) {
  return peranDariPortal(portal) == role;
}

String pesanErrorAuth(String code, [String? fallback]) {
  switch (code) {
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
      return 'Email atau kata sandi salah. Periksa kembali.';
    case 'email-already-in-use':
      return 'Email ini sudah terdaftar. Silakan masuk.';
    case 'invalid-email':
      return 'Format email tidak valid.';
    case 'weak-password':
      return 'Kata sandi terlalu lemah. Minimal 6 karakter.';
    case 'too-many-requests':
      return 'Terlalu banyak percobaan. Coba lagi beberapa saat.';
    case 'network-request-failed':
      return 'Tidak ada koneksi internet.';
    case 'operation-not-allowed':
      return 'Masuk dengan email dan kata sandi belum diaktifkan.';
    default:
      return fallback ?? 'Gagal memproses akun. Coba lagi.';
  }
}
