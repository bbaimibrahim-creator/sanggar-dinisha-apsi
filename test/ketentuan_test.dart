import 'package:flutter_test/flutter_test.dart';
import 'package:sanggar_dinisha_firebase/ketentuan.dart';

void main() {
  test('ketentuan dipisah per baris dan baris kosong dibuang', () {
    expect(rapikanKetentuan('  DP 30%  \n\n Denda telat \n   '), ['DP 30%', 'Denda telat']);
    expect(rapikanKetentuan('   \n'), isEmpty);
  });

  test('ketentuan awal tidak kosong', () {
    expect(ketentuanSewaDefault, isNotEmpty);
  });
}
