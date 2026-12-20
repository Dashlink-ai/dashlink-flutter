import 'package:dashlink/dashlink.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ai.dashlink/sdk');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final calls = <MethodCall>[];

  void mockHandler(Future<Object?> Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(calls.clear);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  const legacyMap = <String, Object?>{
    'appUrl': 'myapp://product/1',
    'destinationUrl': 'https://example.com/product/1',
    'fallbackUrl': 'https://example.com',
    'clickId': 'clk_123',
    'isDeferred': '1',
    'matchType': 'deterministic',
    'outcome': 'matched',
    'utmSource': 'newsletter',
    'utmMedium': 'email',
    'utmCampaign': 'spring',
    'shortUrl': 'https://dshl.in/abc',
  };

  group('PendingDynamicLink.fromMap', () {
    test('reads every 1.1.0 field with native camelCase keys', () {
      final link = PendingDynamicLink.fromMap(<String, Object?>{
        ...legacyMap,
        'utmTerm': 'running+shoes',
        'utmContent': 'banner_a',
        'utmId': 'cmp_42',
        'isFirstOpen': true,
        'deepLinkValue': 'product/42',
        'params': <String, String>{'screen': 'product', 'id': '42'},
        'matchConfidence': 0.87,
      });

      expect(link.appUrl, 'myapp://product/1');
      expect(link.isDeferred, isTrue);
      expect(link.utmCampaign, 'spring');
      expect(link.utmTerm, 'running+shoes');
      expect(link.utmContent, 'banner_a');
      expect(link.utmId, 'cmp_42');
      expect(link.isFirstOpen, isTrue);
      expect(link.deepLinkValue, 'product/42');
      expect(link.params, {'screen': 'product', 'id': '42'});
      expect(link.matchConfidence, 0.87);
    });

    test('defaults new fields for a 1.0.x native/edge payload', () {
      final link = PendingDynamicLink.fromMap(legacyMap);

      expect(link.shortUrl, 'https://dshl.in/abc');
      expect(link.utmTerm, isNull);
      expect(link.utmContent, isNull);
      expect(link.utmId, isNull);
      expect(link.isFirstOpen, isFalse);
      expect(link.deepLinkValue, isNull);
      expect(link.params, isEmpty);
      expect(link.matchConfidence, isNull);
    });

    test('const constructor stays source compatible with 1.0.x callers', () {
      const link = PendingDynamicLink(appUrl: 'myapp://home', isDeferred: true);
      expect(link.isDeferred, isTrue);
      expect(link.isFirstOpen, isFalse);
      expect(link.params, isEmpty);
      expect(link.matchConfidence, isNull);
    });

    test('absent values are null, not empty strings (AC-G2-7)', () {
      final link = PendingDynamicLink.fromMap(<String, Object?>{
        ...legacyMap,
        'utmTerm': '',
        'utmContent': null,
        'deepLinkValue': '',
        'params': <String, Object?>{},
      });
      expect(link.utmTerm, isNull);
      expect(link.utmContent, isNull);
      expect(link.deepLinkValue, isNull);
      expect(link.params, isEmpty);
    });

    test('accepts isFirstOpen as bool, 1 or "1" and integer confidence', () {
      expect(
        PendingDynamicLink.fromMap({...legacyMap, 'isFirstOpen': 1}).isFirstOpen,
        isTrue,
      );
      expect(
        PendingDynamicLink.fromMap({...legacyMap, 'isFirstOpen': '1'})
            .isFirstOpen,
        isTrue,
      );
      expect(
        PendingDynamicLink.fromMap({...legacyMap, 'matchConfidence': 1})
            .matchConfidence,
        1.0,
      );
      expect(
        PendingDynamicLink.fromMap({...legacyMap, 'matchConfidence': double.nan})
            .matchConfidence,
        isNull,
      );
    });

    test('keeps only string params entries', () {
      final link = PendingDynamicLink.fromMap(<String, Object?>{
        ...legacyMap,
        'params': <Object?, Object?>{
          'ok': 'yes',
          'nested': <String, String>{'a': 'b'},
          'number': 3,
          7: 'numeric key',
        },
      });
      expect(link.params, {'ok': 'yes'});
    });

    test('round-trips Unicode and emoji in params and deepLinkValue (AC-G1-5)',
        () {
      final original = PendingDynamicLink.fromMap(<String, Object?>{
        ...legacyMap,
        'deepLinkValue': 'promo/👋🏽/日本',
        'params': <String, String>{
          'greeting': 'नमस्ते 🙏🏽',
          'emoji': '👨‍👩‍👧‍👦',
          'flag': '🇮🇳',
        },
        'utmTerm': 'café',
      });

      final roundTripped = PendingDynamicLink.fromMap(original.toMap());

      expect(roundTripped.deepLinkValue, 'promo/👋🏽/日本');
      expect(roundTripped.params['greeting'], 'नमस्ते 🙏🏽');
      expect(roundTripped.params['emoji'], '👨‍👩‍👧‍👦');
      expect(roundTripped.params['flag'], '🇮🇳');
      expect(roundTripped.utmTerm, 'café');
      expect(roundTripped.toMap(), original.toMap());
    });

    test('toMap encodes absent new values as null and params as a map', () {
      final map = PendingDynamicLink.fromMap(legacyMap).toMap();
      expect(map.containsKey('utmTerm'), isTrue);
      expect(map['utmTerm'], isNull);
      expect(map['deepLinkValue'], isNull);
      expect(map['matchConfidence'], isNull);
      expect(map['isFirstOpen'], isFalse);
      expect(map['params'], <String, String>{});
    });
  });

  group('Dashlink method channel', () {
    test('getDynamicLink parses new fields from the bridge map', () async {
      mockHandler((call) async => <String, Object?>{
            ...legacyMap,
            'deepLinkValue': 'home',
            'params': <String, String>{'tab': 'feed'},
            'isFirstOpen': true,
          });
      final link = await Dashlink.getDynamicLink();
      expect(calls.single.method, 'getDynamicLink');
      expect(link!.deepLinkValue, 'home');
      expect(link.params, {'tab': 'feed'});
      expect(link.isFirstOpen, isTrue);
    });

    test('getFirstLink and getLatestLink call native and parse the map',
        () async {
      mockHandler((call) async => <String, Object?>{
            ...legacyMap,
            'utmId': call.method,
          });
      final first = await Dashlink.getFirstLink();
      final latest = await Dashlink.getLatestLink();
      expect(calls.map((c) => c.method), ['getFirstLink', 'getLatestLink']);
      expect(first!.utmId, 'getFirstLink');
      expect(latest!.utmId, 'getLatestLink');
    });

    test('getFirstLink and getLatestLink return null when nothing is stored',
        () async {
      mockHandler((call) async => null);
      expect(await Dashlink.getFirstLink(), isNull);
      expect(await Dashlink.getLatestLink(), isNull);
    });

    test('clearStoredLinks calls native', () async {
      mockHandler((call) async => null);
      await Dashlink.clearStoredLinks();
      expect(calls.single.method, 'clearStoredLinks');
    });

    test('probabilistic matching opt-out passes enabled', () async {
      mockHandler((call) async =>
          call.method == 'isProbabilisticMatchingEnabled' ? false : null);
      await Dashlink.setProbabilisticMatchingEnabled(false);
      expect(calls.single.method, 'setProbabilisticMatchingEnabled');
      expect(calls.single.arguments, {'enabled': false});
      expect(await Dashlink.isProbabilisticMatchingEnabled(), isFalse);
    });

    test('new methods surface native_version_too_old from the bridge',
        () async {
      mockHandler((call) async => throw PlatformException(
            code: 'native_version_too_old',
            message: 'needs native 1.1.0',
          ));
      for (final future in <Future<Object?>>[
        Dashlink.getFirstLink(),
        Dashlink.getLatestLink(),
        Dashlink.clearStoredLinks(),
        Dashlink.setProbabilisticMatchingEnabled(true),
        Dashlink.isProbabilisticMatchingEnabled(),
      ]) {
        await expectLater(
          future,
          throwsA(isA<PlatformException>()
              .having((e) => e.code, 'code', 'native_version_too_old')),
        );
      }
    });

    test('existing methods still work when the bridge omits new fields',
        () async {
      mockHandler((call) async => legacyMap);
      final link = await Dashlink.handleUniversalLink('https://dshl.in/abc');
      expect(link!.clickId, 'clk_123');
      expect(link.params, isEmpty);
    });
  });
}
