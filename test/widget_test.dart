import 'package:flutter_test/flutter_test.dart';

import 'package:sanggar_dinisha_firebase/booking.dart';

void main() {
  test('aturan DP tetap 30 persen', () {
    expect(hitungDPMinimum(500000), 150000);
  });
}
