import 'package:english_buddy/core/models/settings.dart';
import 'package:english_buddy/core/services/pin_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PinService', () {
    test('valid PIN format is 4-6 digits', () {
      expect(PinService.isValidPin('1234'), isTrue);
      expect(PinService.isValidPin('123456'), isTrue);
      expect(PinService.isValidPin('12a4'), isFalse);
      expect(PinService.isValidPin('123'), isFalse);
    });
    test('hash is salted and verifies', () {
      final s1 = PinService.newSalt(), s2 = PinService.newSalt();
      expect(s1, isNot(s2));
      final h = PinService.hash('2580', s1);
      expect(h, isNot(contains('2580')));
      expect(PinService.hash('2580', s2), isNot(h));
      expect(PinService.verify('2580', s1, h), isTrue);
      expect(PinService.verify('2581', s1, h), isFalse);
    });
  });

  group('AppSettings', () {
    test('defaults are sensible', () {
      const s = AppSettings();
      expect(s.childName, 'Ayan');
      expect(s.dailyMinutes, 25);
      expect(s.marathiEnabled, isTrue);
      expect(s.onlineAiEnabled, isFalse);
      expect(s.backendToken, isEmpty);
    });
    test('round-trips through encode/decode', () {
      final s = const AppSettings().copyWith(
        onboarded: true, childName: 'Riya', dailyMinutes: 30, difficulty: 2, marathiEnabled: false,
        onlineAiEnabled: true, backendUrl: 'https://x.example', disabledTopics: {'animals'}, speechRate: 0.4,
      );
      final d = AppSettings.decode(s.encode());
      expect(d.childName, 'Riya');
      expect(d.dailyMinutes, 30);
      expect(d.difficulty, 2);
      expect(d.marathiEnabled, isFalse);
      expect(d.onlineAiEnabled, isTrue);
      expect(d.backendUrl, 'https://x.example');
      expect(d.disabledTopics, {'animals'});
      expect(d.speechRate, 0.4);
    });
    test('missing or empty stored settings fall back to defaults', () {
      expect(AppSettings.decode(null).onboarded, isFalse);
      expect(AppSettings.decode('').childName, 'Ayan');
    });
  });
}
