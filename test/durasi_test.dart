import 'package:flutter_test/flutter_test.dart';
import 'package:sanggar_dinisha_firebase/booking.dart';

void main() {
  test('lama sewa dihitung dari selisih tanggal, minimal 1 hari', () {
    expect(lamaSewaHari(DateTime(2026, 12, 1), DateTime(2026, 12, 4)), 3);
    expect(lamaSewaHari(DateTime(2026, 12, 1), DateTime(2026, 12, 1)), 1);
    expect(lamaSewaHari(DateTime(2026, 12, 30), DateTime(2027, 1, 9)), 10);
  });

  test('total sewa = harga per hari x jumlah x lama hari', () {
    expect(hitungTotalSewa(50000, 2, DateTime(2026, 12, 1), DateTime(2026, 12, 6)), 500000);
  });
}
