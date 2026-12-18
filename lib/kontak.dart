import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const nomorWhatsAppSanggar = '085782280447';
const instagramSanggar = 'sanggar_dinisha';

String nomorWaInternasional(String nomor) {
  final d = nomor.replaceAll(RegExp(r'[^0-9]'), '');
  return d.startsWith('0') ? '62${d.substring(1)}' : d;
}

Uri tautanWhatsApp([String pesan = '']) => Uri.parse(
      'https://wa.me/${nomorWaInternasional(nomorWhatsAppSanggar)}'
      '${pesan.isEmpty ? '' : '?text=${Uri.encodeComponent(pesan)}'}',
    );

Uri get tautanInstagram => Uri.parse('https://instagram.com/$instagramSanggar');

String pesanKonfirmasiPesanan({
  required String noPesanan,
  required String kostum,
  required String tanggalSewa,
  required String tanggalKembali,
  required String total,
  required String dpMinimum,
}) =>
    'Halo Sanggar Dinisha, saya ingin konfirmasi pesanan:\n'
    'No. pesanan: $noPesanan\n'
    'Kostum: $kostum\n'
    'Tanggal sewa: $tanggalSewa\n'
    'Tanggal kembali: $tanggalKembali\n'
    'Total: $total\n'
    'DP minimum: $dpMinimum\n'
    'Mohon info pembayaran DP. Terima kasih.';

Future<void> bukaTautan(BuildContext context, Uri uri) async {
  var berhasil = false;
  try {
    berhasil = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!berhasil && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Tidak bisa membuka tautan')));
  }
}

Future<void> tampilkanHubungi(BuildContext context) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Hubungi Sanggar Dinisha',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF25D366),
                  child: Icon(Icons.chat, color: Colors.white),
                ),
                title: const Text('WhatsApp'),
                subtitle: const Text(nomorWhatsAppSanggar),
                trailing: const Icon(Icons.open_in_new),
                onTap: () {
                  Navigator.pop(ctx);
                  bukaTautan(context,
                      tautanWhatsApp('Halo Sanggar Dinisha, saya mau bertanya tentang sewa kostum.'));
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE91E8C),
                  child: Icon(Icons.camera_alt_outlined, color: Colors.white),
                ),
                title: const Text('Instagram'),
                subtitle: const Text('@$instagramSanggar'),
                trailing: const Icon(Icons.open_in_new),
                onTap: () {
                  Navigator.pop(ctx);
                  bukaTautan(context, tautanInstagram);
                },
              ),
            ],
          ),
        ),
      ),
    );
