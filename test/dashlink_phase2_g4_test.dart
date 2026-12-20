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

  void mockError(String code, {String? message, Object? details}) {
    mockHandler((_) async => throw PlatformException(
          code: code,
          message: message,
          details: details,
        ));
  }

  setUp(calls.clear);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  const full = CreateLinkOptions(
    destinationUrl: 'https://example.com/p/42',
    templateId: 'TPL-0001',
    deepLinkValue: 'product/42',
    params: {'promo': 'SPRING'},
    utm: CreateLinkUtm(
      source: 'app',
      medium: 'share',
      campaign: 'invite',
      term: 'spring',
      content: 'banner',
    ),
    backHalf: 'spring42',
    title: 'Product 42',
    dedupeKey: 'user-123:product-42',
    expiresInSeconds: 3600,
  );

  Future<DashlinkException> failure() async {
    try {
      await Dashlink.createLink(full);
    } on DashlinkException catch (e) {
      return e;
    }
    fail('expected DashlinkException');
  }

  group('CreateLinkOptions serialization', () {
    test('toMap uses camelCase channel keys and nested utm', () {
      expect(full.toMap(), {
        'destinationUrl': 'https://example.com/p/42',
        'templateId': 'TPL-0001',
        'deepLinkValue': 'product/42',
        'params': {'promo': 'SPRING'},
        'utm': {
          'source': 'app',
          'medium': 'share',
          'campaign': 'invite',
          'term': 'spring',
          'content': 'banner',
        },
        'backHalf': 'spring42',
        'title': 'Product 42',
        'dedupeKey': 'user-123:product-42',
        'expiresInSeconds': 3600,
      });
    });

    test('toJson matches the POST /api/v1/sdk/create_link wire names', () {
      expect(full.toJson(), {
        'destination_url': 'https://example.com/p/42',
        'template_id': 'TPL-0001',
        'deep_link_value': 'product/42',
        'params': {'promo': 'SPRING'},
        'utm': {
          'source': 'app',
          'medium': 'share',
          'campaign': 'invite',
          'term': 'spring',
          'content': 'banner',
        },
        'back_half': 'spring42',
        'title': 'Product 42',
        'dedupe_key': 'user-123:product-42',
        'expires_in_seconds': 3600,
      });
    });

    test('null and empty optionals are omitted so template defaults apply', () {
      const minimal = CreateLinkOptions(
        destinationUrl: 'https://example.com/',
        templateId: '',
        params: {},
        utm: CreateLinkUtm(source: ''),
        title: '',
      );
      expect(minimal.toMap(), {'destinationUrl': 'https://example.com/'});
      expect(minimal.toJson(), {'destination_url': 'https://example.com/'});
    });

    test('partial utm keeps only the set fields', () {
      const o = CreateLinkOptions(
        destinationUrl: 'https://example.com/',
        utm: CreateLinkUtm(source: 'app', campaign: 'invite'),
      );
      expect(o.toJson()['utm'], {'source': 'app', 'campaign': 'invite'});
    });

    test(
        'omitted destinationUrl with templateId is left out so the template destination applies',
        () {
      const o = CreateLinkOptions(templateId: 'TPL-0001');
      expect(o.destinationUrl, isNull);
      expect(o.toMap(), {'templateId': 'TPL-0001'});
      expect(o.toMap().containsKey('destinationUrl'), isFalse);
      expect(o.toJson(), {'template_id': 'TPL-0001'});
      expect(o.toJson().containsKey('destination_url'), isFalse);
    });

    test('blank destinationUrl with templateId is left out', () {
      const o = CreateLinkOptions(destinationUrl: '', templateId: 'TPL-0001');
      expect(o.toMap(), {'templateId': 'TPL-0001'});
      expect(o.toJson(), {'template_id': 'TPL-0001'});
    });

    test('params map is copied, not shared', () {
      final params = {'a': '1'};
      final o = CreateLinkOptions(
        destinationUrl: 'https://example.com/',
        params: params,
      );
      (o.toMap()['params'] as Map)['b'] = '2';
      expect(params, {'a': '1'});
    });
  });

  group('createLink success', () {
    test('sends createLink with the serialized options and parses the result',
        () async {
      mockHandler((_) async => {
            'url': 'https://yourbrand.dshl.in/Ab12Cd',
            'backHalf': 'Ab12Cd',
            'domain': 'yourbrand.dshl.in',
            'reused': false,
          });
      final link = await Dashlink.createLink(full);
      expect(calls.single.method, 'createLink');
      expect(calls.single.arguments, full.toMap());
      expect(link.url, 'https://yourbrand.dshl.in/Ab12Cd');
      expect(link.backHalf, 'Ab12Cd');
      expect(link.domain, 'yourbrand.dshl.in');
      expect(link.reused, isFalse);
    });

    test(
        'omitted destinationUrl with templateId sends only templateId on the channel',
        () async {
      mockHandler((_) async => {
            'url': 'https://yourbrand.dshl.in/Tmpl01',
            'backHalf': 'Tmpl01',
            'domain': 'yourbrand.dshl.in',
            'reused': false,
          });
      final link = await Dashlink.createLink(
          const CreateLinkOptions(templateId: 'TPL-0001'));
      expect(calls.single.method, 'createLink');
      expect(calls.single.arguments, {'templateId': 'TPL-0001'});
      expect((calls.single.arguments as Map).containsKey('destinationUrl'),
          isFalse);
      expect(link.backHalf, 'Tmpl01');
    });

    test('reused: true (24 h dedupe or Idempotency-Key replay)', () async {
      mockHandler((_) async => {
            'url': 'https://yourbrand.dshl.in/Ab12Cd',
            'backHalf': 'Ab12Cd',
            'domain': 'yourbrand.dshl.in',
            'reused': true,
          });
      final link = await Dashlink.createLink(
          const CreateLinkOptions(destinationUrl: 'https://example.com/p/42'));
      expect(link.reused, isTrue);
    });

    test('CreatedLink.fromMap tolerates missing reused', () {
      final link = CreatedLink.fromMap({
        'url': 'https://x.dshl.in/a',
        'backHalf': 'a',
        'domain': 'x.dshl.in',
      });
      expect(link.reused, isFalse);
      expect(link.toMap()['reused'], isFalse);
    });
  });

  group('createLink typed errors', () {
    const cases = <String, int>{
      'unauthorized': 401,
      'quota_exceeded': 402,
      'scope_missing': 403,
      'sdk_create_disabled': 403,
      'key_owner_invalid': 403,
      'invalid_destination': 422,
      'domain_not_allowed': 422,
      'allow_list_empty': 422,
      'template_not_found': 422,
      'back_half_taken': 422,
      'network': 0,
    };
    for (final entry in cases.entries) {
      test(entry.key, () async {
        mockError(entry.key,
            message: 'msg $entry.key',
            details: {'statusCode': entry.value, 'serverCode': entry.key});
        final e = await failure();
        expect(e.code, entry.key);
        expect(e.message, 'msg $entry.key');
        expect(e.statusCode, entry.value);
        expect(e.retryAfterSeconds, isNull);
      });
    }

    test('rate_limited carries retryAfterSeconds from Retry-After', () async {
      mockError('rate_limited', details: {
        'statusCode': 429,
        'serverCode': 'rate_limited',
        'retryAfterSeconds': 42,
      });
      final e = await failure();
      expect(e.code, DashlinkErrorCodes.rateLimited);
      expect(e.isRateLimited, isTrue);
      expect(e.retryAfterSeconds, 42);
      expect(e.statusCode, 429);
    });

    test(
        'daily_cap_exceeded mapped by native to rate_limited keeps server code',
        () async {
      mockError('rate_limited', details: {
        'statusCode': 429,
        'serverCode': 'daily_cap_exceeded',
        'retryAfterSeconds': 3600,
      });
      final e = await failure();
      expect(e.code, 'rate_limited');
      expect(e.serverCode, 'daily_cap_exceeded');
      expect(e.retryAfterSeconds, 3600);
    });

    test('rate_limited without Retry-After has null retryAfterSeconds',
        () async {
      mockError('rate_limited', details: {'statusCode': 429});
      final e = await failure();
      expect(e.retryAfterSeconds, isNull);
    });

    test('retryAfterSeconds given as a bare integer detail is parsed',
        () async {
      mockError('rate_limited', details: 7);
      final e = await failure();
      expect(e.retryAfterSeconds, 7);
    });

    test('subscription_required is api_error carrying the server code',
        () async {
      mockError('api_error', details: {
        'statusCode': 403,
        'serverCode': 'subscription_required',
      });
      final e = await failure();
      expect(e.code, DashlinkErrorCodes.apiError);
      expect(e.serverCode, 'subscription_required');
      expect(e.statusCode, 403);
    });

    test('other 422 validation codes are api_error', () async {
      for (final code in [
        'invalid_title',
        'invalid_back_half',
        'invalid_expiration',
        'invalid_dedupe_key',
        'deep_link_data_invalid',
      ]) {
        mockError('api_error',
            details: {'statusCode': 422, 'serverCode': code});
        final e = await failure();
        expect(e.code, 'api_error');
        expect(e.serverCode, code);
      }
    });

    test('unknown native code becomes api_error and is kept as serverCode',
        () async {
      mockError('something_new');
      final e = await failure();
      expect(e.code, 'api_error');
      expect(e.serverCode, 'something_new');
    });

    test('null native result is api_error', () async {
      mockHandler((_) async => null);
      final e = await failure();
      expect(e.code, 'api_error');
    });

    test('DashlinkException.toString includes code and retryAfterSeconds', () {
      const e = DashlinkException(
          code: 'rate_limited', retryAfterSeconds: 5, message: 'slow down');
      expect(e.toString(),
          'DashlinkException(code: rate_limited, retryAfterSeconds: 5, message: slow down)');
    });
  });

  group('AC-X-1 native_version_too_old', () {
    test('createLink on an older native SDK throws native_version_too_old',
        () async {
      mockError('native_version_too_old',
          message: 'Dashlink.createLink needs a native dashlink-android build '
              'that includes the G4 createLink API');
      final e = await failure();
      expect(e.code, DashlinkErrorCodes.nativeVersionTooOld);
      expect(e.code, 'native_version_too_old');
    });

    test('createLink when the plugin build lacks the method', () async {
      // No mock handler: the channel answers notImplemented -> MissingPluginException.
      try {
        await Dashlink.createLink(full);
        fail('expected DashlinkException');
      } on DashlinkException catch (e) {
        expect(e.code, 'native_version_too_old');
      }
    });

    test('setApiBaseUrl on an older native SDK throws native_version_too_old',
        () async {
      mockError('native_version_too_old');
      try {
        await Dashlink.setApiBaseUrl('https://stagingapi.dashlink.ai');
        fail('expected DashlinkException');
      } on DashlinkException catch (e) {
        expect(e.code, 'native_version_too_old');
      }
    });

    test('existing methods are unaffected by the G4 error type', () async {
      mockHandler((_) async => null);
      await Dashlink.configure('dlk_sdk_test');
      expect(calls.single.method, 'configure');
    });
  });

  group('setApiBaseUrl', () {
    test('forwards the url', () async {
      mockHandler((_) async => null);
      await Dashlink.setApiBaseUrl('https://stagingapi.dashlink.ai');
      expect(calls.single.method, 'setApiBaseUrl');
      expect(calls.single.arguments, {'url': 'https://stagingapi.dashlink.ai'});
    });

    test('rejects non-http(s) or relative urls locally', () async {
      mockHandler((_) async => null);
      for (final bad in ['stagingapi.dashlink.ai', 'ftp://x.example', '']) {
        try {
          await Dashlink.setApiBaseUrl(bad);
          fail('expected DashlinkException for "$bad"');
        } on DashlinkException catch (e) {
          expect(e.code, DashlinkErrorCodes.invalidArgument);
        }
      }
      expect(calls, isEmpty);
    });
  });
}
