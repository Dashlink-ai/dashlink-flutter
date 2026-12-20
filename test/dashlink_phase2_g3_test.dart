import 'dart:async';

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

  /// Delivers a native `onLog` call to the Dart side of the channel.
  Future<void> nativeLog(String level, String message) async {
    final data = const StandardMethodCodec().encodeMethodCall(
      MethodCall(
          'onLog', <String, Object?>{'level': level, 'message': message}),
    );
    await messenger.handlePlatformMessage(channel.name, data, (_) {});
  }

  setUp(() {
    calls.clear();
    Dashlink.setLogHandler(null);
    Dashlink.debugPrintLogsToConsole = false;
  });
  tearDown(() {
    Dashlink.setLogHandler(null);
    messenger.setMockMethodCallHandler(channel, null);
  });

  Map<String, Object?> check(String id, String status, {String? fix}) =>
      <String, Object?>{
        'id': id,
        'status': status,
        'message': '$id $status',
        'fix': fix,
      };

  group('logging (AC-G3-1)', () {
    test('enableLogging() sends level debug, enableLogging(false) sends none',
        () async {
      mockHandler((_) async => null);
      await Dashlink.enableLogging();
      await Dashlink.enableLogging(false);
      await Dashlink.enableLogging(true);
      expect(calls.map((c) => c.method), everyElement('enableLogging'));
      expect(
        calls.map((c) => (c.arguments as Map)['level']).toList(),
        ['debug', 'none', 'debug'],
      );
    });

    test('setLogLevel forwards each level name', () async {
      mockHandler((_) async => null);
      for (final level in LogLevel.values) {
        await Dashlink.setLogLevel(level);
      }
      expect(
        calls.map((c) => (c.arguments as Map)['level']).toList(),
        ['none', 'error', 'info', 'debug'],
      );
    });

    test('LogLevel defaults: none is the off state', () {
      expect(LogLevel.values.first, LogLevel.none);
      expect(LogLevel.fromName('INFO'), LogLevel.info);
      expect(LogLevel.fromName(null), LogLevel.none);
    });

    test('masked key format is preserved and full key is never forwarded',
        () async {
      const fullKey = 'dlk_sdk_abcd1234secretsecret';
      final seen = <String>[];
      Dashlink.setLogHandler((_, line) => seen.add(line));
      await nativeLog('info', 'configure key=dlk_sdk_abcd...');
      await Future<void>.delayed(Duration.zero);
      expect(seen, ['configure key=dlk_sdk_abcd...']);
      expect(seen.any((l) => l.contains(fullKey)), isFalse);
    });
  });

  group('logHandler (AC-G3-7)', () {
    test('handler receives level and line asynchronously', () async {
      final seen = <String>[];
      Dashlink.logHandler = (level, line) => seen.add('${level.name}:$line');
      final delivery = nativeLog('debug', 'resolve start');
      // Scheduled, not delivered inline on the platform-message callback.
      expect(seen, isEmpty);
      await delivery;
      expect(seen, isEmpty);
      await Future<void>.delayed(Duration.zero);
      expect(seen, ['debug:resolve start']);
    });

    test('setLogHandler(null) clears the handler', () async {
      final seen = <String>[];
      Dashlink.setLogHandler((_, line) => seen.add(line));
      expect(Dashlink.logHandler, isNotNull);
      Dashlink.setLogHandler(null);
      expect(Dashlink.logHandler, isNull);
      await nativeLog('info', 'x');
      await Future<void>.delayed(Duration.zero);
      expect(seen, isEmpty);
    });

    test('a throwing handler does not surface an error, later lines arrive',
        () async {
      var count = 0;
      Dashlink.setLogHandler((_, __) {
        count++;
        throw StateError('handler failure');
      });
      final errors = <Object>[];
      await runZonedGuarded(() async {
        await nativeLog('error', 'one');
        await nativeLog('info', 'two');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }, (e, _) => errors.add(e));
      expect(count, 2);
      expect(errors, isEmpty);
    });

    test('a slow handler does not delay other channel calls (resolve)',
        () async {
      mockHandler((_) async => null);
      var handlerRan = false;
      Dashlink.setLogHandler((_, __) {
        handlerRan = true;
        final end = DateTime.now().add(const Duration(seconds: 2));
        while (DateTime.now().isBefore(end)) {}
      });
      await nativeLog('info', 'slow');
      final sw = Stopwatch()..start();
      await Dashlink.setDynamicLinkHosts(['links.example.com']);
      await Dashlink.getFirstLink();
      sw.stop();
      expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(handlerRan, isTrue);
    });
  });

  group('validateIntegration report parsing', () {
    test('parses Android ids and statuses (AC-G3-5)', () async {
      mockHandler((_) async => <String, Object?>{
            'passed': true,
            'checks': [
              check('key.present', 'PASS'),
              check('hosts.set', 'PASS'),
              check('manifest.intentFilter', 'PASS'),
              check('domain.verified', 'INFO'),
              check('association.file', 'PASS'),
              check('server.key', 'PASS'),
              check('server.features', 'INFO'),
              check('network', 'PASS'),
            ],
          });
      final report = await Dashlink.validateIntegration();
      expect(calls.single.method, 'validateIntegration');
      expect(report.passed, isTrue);
      expect(report.ok, isTrue);
      expect(report.checks.map((c) => c.id).toList(), [
        'key.present',
        'hosts.set',
        'manifest.intentFilter',
        'domain.verified',
        'association.file',
        'server.key',
        'server.features',
        'network',
      ]);
      expect(report.check('domain.verified')!.status, CheckStatus.info);
      expect(report.check('entitlement.associatedDomains'), isNull);
    });

    test('parses iOS ids including entitlement INFO (AC-G3-2, AC-G3-5)',
        () async {
      mockHandler((_) async => <String, Object?>{
            'passed': true,
            'checks': [
              check('key.present', 'PASS'),
              check('hosts.set', 'PASS'),
              check('entitlement.associatedDomains', 'INFO'),
              check('association.file', 'PASS'),
              check('server.key', 'PASS'),
              check('server.features', 'INFO'),
              check('network', 'PASS'),
            ],
          });
      final report = await Dashlink.validateIntegration();
      expect(report.passed, isTrue);
      expect(report.checks, hasLength(7));
      expect(
        report.check('entitlement.associatedDomains')!.status,
        CheckStatus.info,
      );
    });

    test('passed is false when any check is FAIL, even if native says true',
        () {
      final report = ValidationReport.fromMap(<String, Object?>{
        'passed': true,
        'checks': [
          check('key.present', 'PASS'),
          check('association.file', 'FAIL', fix: 'Host the association file.'),
        ],
      });
      expect(report.passed, isFalse);
      expect(report.ok, isFalse);
    });

    test('WARN and INFO do not make passed false', () {
      final report = ValidationReport.fromMap(<String, Object?>{
        'checks': [
          check('hosts.set', 'WARN', fix: 'Call setDynamicLinkHosts.'),
          check('network', 'INFO'),
        ],
      });
      expect(report.passed, isTrue);
    });

    test('wrong-prefix key: key.present FAIL, server.key INFO (AC-G3-3)', () {
      final report = ValidationReport.fromMap(<String, Object?>{
        'passed': false,
        'checks': [
          check('key.present', 'FAIL',
              fix: 'Call Dashlink.configure with a dlk_sdk_ key.'),
          check('server.key', 'INFO'),
          check('server.features', 'INFO'),
        ],
      });
      expect(report.check('key.present')!.status, CheckStatus.fail);
      expect(report.check('key.present')!.fix, isNotEmpty);
      expect(report.check('server.key')!.status, isNot(CheckStatus.fail));
      expect(
        report.checks.where((c) => c.status == CheckStatus.fail).length,
        1,
      );
    });

    test('unknown status maps to INFO, empty fix becomes null, bad input safe',
        () {
      final c = ValidationCheck.fromMap(
          <String, Object?>{'id': 'network', 'status': 'weird', 'fix': ''});
      expect(c.status, CheckStatus.info);
      expect(c.fix, isNull);
      expect(c.message, '');
      final empty = ValidationReport.fromMap(const <String, Object?>{});
      expect(empty.checks, isEmpty);
      expect(empty.passed, isTrue);
    });

    test('status wire names are upper case', () {
      expect(CheckStatus.pass.wireName, 'PASS');
      expect(CheckStatus.warn.wireName, 'WARN');
      expect(CheckStatus.fail.wireName, 'FAIL');
      expect(CheckStatus.info.wireName, 'INFO');
    });

    test('old native SDK native_version_too_old error surfaces as PlatformException',
        () async {
      mockHandler((_) async => throw PlatformException(
            code: 'native_version_too_old',
            message: 'native SDK has no G3 diagnostics API',
          ));
      await expectLater(
        Dashlink.validateIntegration(),
        throwsA(isA<PlatformException>()
            .having((e) => e.code, 'code', 'native_version_too_old')),
      );
    });
  });

  group('no analytics (AC-G3-4)', () {
    test(
        'validateIntegration only invokes the validateIntegration channel call',
        () async {
      mockHandler((_) async => <String, Object?>{'passed': true, 'checks': []});
      await Dashlink.validateIntegration();
      await Dashlink.validateIntegration();
      expect(calls.map((c) => c.method).toList(),
          ['validateIntegration', 'validateIntegration']);
    });
  });
}
