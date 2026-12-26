// ChannelPlayBilling over mocked MethodChannel / EventChannel handlers.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/wallet/data/services/channel_play_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const method = MethodChannel(ChannelPlayBilling.methodChannelName);
  const events = EventChannel(ChannelPlayBilling.eventChannelName);

  late List<MethodCall> calls;
  late Future<Object?> Function(MethodCall call) handler;
  late MockStreamHandlerEventSink? sink;
  late ChannelPlayBilling billing;

  setUp(() {
    calls = [];
    sink = null;
    handler = (_) async => null;
    messenger.setMockMethodCallHandler(method, (call) {
      calls.add(call);
      return handler(call);
    });
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (arguments, eventSink) => sink = eventSink,
        onCancel: (arguments) => sink = null,
      ),
    );
    billing = ChannelPlayBilling();
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(method, null);
    messenger.setMockStreamHandler(events, null);
  });

  Map<String, Object?> purchaseMap([Map<String, Object?> extra = const {}]) => {
    'purchaseToken': 'secret-token',
    'productIds': ['coins_starter'],
    'orderId': 'GPA.1',
    'purchaseState': 'purchased',
    'isAcknowledged': false,
    'obfuscatedAccountId': 'acc',
    'obfuscatedProfileId': 'lvz_cp_9',
    ...extra,
  };

  test('connect sends the userChoice flag', () async {
    await billing.connect(userChoice: true);
    await billing.connect();
    expect(calls.map((c) => c.method), ['connect', 'connect']);
    expect(calls[0].arguments, {'userChoice': true});
    expect(calls[1].arguments, {'userChoice': false});
  });

  test('connect accepts an OK code and a reply without one', () async {
    handler = (_) async => {'responseCode': PlayResponseCode.ok};
    await billing.connect();
    handler = (_) async => null;
    await billing.connect();
  });

  test('connect throws for a non-OK response code', () async {
    handler = (_) async => {'responseCode': 3};
    await expectLater(
      billing.connect(),
      throwsA(
        isA<PlayBillingException>().having(
          (e) => e.responseCode,
          'responseCode',
          3,
        ),
      ),
    );
  });

  test('queryProducts parses products and drops id-less entries', () async {
    handler = (_) async => [
      {
        'productId': 'coins_starter',
        'formattedPrice': '₹20.00',
        'priceMicros': 20000000,
        'currencyCode': 'INR',
      },
      {'formattedPrice': 'x'},
      'junk',
    ];
    final products = await billing.queryProducts(['coins_starter']);
    expect(calls.single.arguments, {
      'productIds': ['coins_starter'],
    });
    expect(products, [
      const PlayProduct(
        productId: 'coins_starter',
        formattedPrice: '₹20.00',
        priceMicros: 20000000,
        currencyCode: 'INR',
      ),
    ]);
  });

  test('queryProducts tolerates a null answer', () async {
    expect(await billing.queryProducts(['a']), isEmpty);
  });

  test(
    'launch sends the obfuscated ids and returns the response code',
    () async {
      handler = (_) async => {'responseCode': 1};
      final result = await billing.launch(
        productId: 'coins_starter',
        obfuscatedAccountId: 'acc',
        obfuscatedProfileId: 'lvz_cp_9',
      );
      expect(calls.single.arguments, {
        'productId': 'coins_starter',
        'obfuscatedAccountId': 'acc',
        'obfuscatedProfileId': 'lvz_cp_9',
      });
      expect(result.isUserCanceled, isTrue);
      expect(result.isOk, isFalse);
    },
  );

  test('launch with a missing code is an error code, not OK', () async {
    final result = await billing.launch(
      productId: 'p',
      obfuscatedAccountId: 'a',
      obfuscatedProfileId: 'b',
    );
    expect(result.responseCode, PlayResponseCode.error);
    expect(result.isOk, isFalse);
  });

  test('queryPurchases maps states and drops token-less maps', () async {
    handler = (_) async => [
      purchaseMap(),
      purchaseMap({'purchaseToken': 't2', 'purchaseState': 'pending'}),
      purchaseMap({'purchaseToken': 't3', 'purchaseState': 'weird'}),
      purchaseMap({'purchaseToken': ''}),
      {'productIds': []},
    ];
    final purchases = await billing.queryPurchases();
    expect(purchases.map((p) => p.purchaseState), [
      PlayPurchaseState.purchased,
      PlayPurchaseState.pending,
      PlayPurchaseState.unspecified,
    ]);
    final first = purchases.first;
    expect(first.productId, 'coins_starter');
    expect(first.orderId, 'GPA.1');
    expect(first.obfuscatedProfileId, 'lvz_cp_9');
    expect(first.isAcknowledged, isFalse);
  });

  test('purchase toString never shows the token', () {
    final purchase = const PlayPurchase(
      purchaseToken: 'secret-token',
      productIds: ['p'],
      purchaseState: PlayPurchaseState.purchased,
    );
    expect(purchase.toString(), isNot(contains('secret-token')));
    const choice = PlayUserChoiceSelected(
      externalTransactionToken: 'ext-secret',
      productIds: ['p'],
    );
    expect(choice.toString(), isNot(contains('ext-secret')));
  });

  test('platform errors become PlayBillingException with the code', () async {
    handler = (_) async => throw PlatformException(
      code: 'query_failed',
      message: 'boom',
      details: {'responseCode': 6},
    );
    await expectLater(
      billing.queryPurchases(),
      throwsA(
        isA<PlayBillingException>()
            .having((e) => e.code, 'code', 'query_failed')
            .having((e) => e.responseCode, 'responseCode', 6)
            .having((e) => e.isNotConnected, 'isNotConnected', isFalse),
      ),
    );
    handler = (_) async => throw PlatformException(code: 'not_connected');
    await expectLater(
      billing.queryProducts(['a']),
      throwsA(
        isA<PlayBillingException>().having(
          (e) => e.isNotConnected,
          'isNotConnected',
          isTrue,
        ),
      ),
    );
  });

  test('a missing plugin is reported as unavailable', () async {
    messenger.setMockMethodCallHandler(method, null);
    await expectLater(
      billing.connect(),
      throwsA(
        isA<PlayBillingException>().having(
          (e) => e.code,
          'code',
          'unavailable',
        ),
      ),
    );
  });

  test('endConnection calls the channel', () async {
    await billing.endConnection();
    expect(calls.single.method, 'endConnection');
  });

  test(
    'events: purchases and user choice are parsed, junk is skipped',
    () async {
      final received = <PlayBillingEvent>[];
      final sub = billing.events.listen(received.add);
      await Future<void>.delayed(Duration.zero);
      sink!
        ..success({
          'type': 'purchases',
          'responseCode': 0,
          'purchases': [purchaseMap()],
        })
        ..success({
          'type': 'purchases',
          'responseCode': 1,
          'purchases': <Object?>[],
        })
        ..success({
          'type': 'userChoice',
          'externalTransactionToken': 'ext',
          'productIds': ['coins_starter'],
        })
        ..success({'type': 'userChoice', 'externalTransactionToken': ''})
        ..success({'type': 'other'})
        ..success('junk');
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(received, hasLength(3));
      final updated = received[0] as PlayPurchasesUpdated;
      expect(updated.responseCode, 0);
      expect(updated.purchases.single.purchaseToken, 'secret-token');
      final canceled = received[1] as PlayPurchasesUpdated;
      expect(canceled.responseCode, PlayResponseCode.userCanceled);
      expect(canceled.purchases, isEmpty);
      final choice = received[2] as PlayUserChoiceSelected;
      expect(choice.externalTransactionToken, 'ext');
      expect(choice.productIds, ['coins_starter']);
    },
  );
}
