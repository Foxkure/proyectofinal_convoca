import 'package:finalproject/core/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('no-es-correo'), isNotNull);
      expect(Validators.email('ana@ejemplo.com'), isNull);
    });

    test('password', () {
      expect(Validators.password(''), isNotNull);
      expect(Validators.password('12345'), isNotNull);
      expect(Validators.password('123456'), isNull);
    });

    test('confirmPassword', () {
      final v = Validators.confirmPassword(() => 'secreto1');
      expect(v('otro'), isNotNull);
      expect(v('secreto1'), isNull);
    });

    test('name', () {
      expect(Validators.name(' '), isNotNull);
      expect(Validators.name('A'), isNotNull);
      expect(Validators.name('Ana'), isNull);
    });
  });
}
