import 'dart:async';

import 'package:flutter/services.dart';

import '../../../../core/utils/json_read.dart';
import '../../domain/services/play_billing.dart';

/// [PlayBilling] over the native `PlayBillingChannel` (Kotlin). Maps are
/// parsed defensively; nothing here logs purchase or transaction tokens.
class ChannelPlayBilling implements PlayBilling {
  ChannelPlayBilling({MethodChannel? method, EventChannel? eventChannel})
    : _method = method ?? const MethodChannel(methodChannelName),
      _events = eventChannel ?? const EventChannel(eventChannelName);

  static const methodChannelName = 'luvzy/play_billing';
  static const eventChannelName = 'luvzy/play_billing/events';

  final MethodChannel _method;
  final EventChannel _events;

  Stream<PlayBillingEvent>? _stream;

  @override
  Future<void> connect({bool userChoice = false}) async {
    final raw = await _call<Object?>('connect', {'userChoice': userChoice});
    // A reply without a code is taken as connected; any other code is not.
    final code = raw is Map ? asIntOrNull(raw['responseCode']) : null;
    if (code != null && code != PlayResponseCode.ok) {
      throw PlayBillingException('connect_failed', responseCode: code);
    }
  }

  @override
  Future<List<PlayProduct>> queryProducts(List<String> productIds) async {
    final raw = await _call<Object?>('queryProducts', {
      'productIds': productIds,
    });
    return [
      for (final item in asList(raw))
        if (_product(item) case final product?) product,
    ];
  }

  @override
  Future<PlayLaunchResult> launch({
    required String productId,
    required String obfuscatedAccountId,
    required String obfuscatedProfileId,
  }) async {
    final raw = await _call<Object?>('launch', {
      'productId': productId,
      'obfuscatedAccountId': obfuscatedAccountId,
      'obfuscatedProfileId': obfuscatedProfileId,
    });
    return PlayLaunchResult(
      asInt(asMap(raw)['responseCode'], PlayResponseCode.error),
    );
  }

  @override
  Future<List<PlayPurchase>> queryPurchases() async =>
      _purchases(await _call<Object?>('queryPurchases'));

  @override
  Stream<PlayBillingEvent> get events => _stream ??= _events
      .receiveBroadcastStream()
      .map(_event)
      .where((event) => event != null)
      .cast<PlayBillingEvent>();

  @override
  Future<void> endConnection() => _call<Object?>('endConnection');

  Future<T?> _call<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _method.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw PlayBillingException(
        error.code,
        responseCode: _responseCodeOf(error.details),
        message: error.message,
      );
    } on MissingPluginException {
      throw const PlayBillingException('unavailable');
    }
  }

  static int? _responseCodeOf(Object? details) {
    if (details is Map) return asIntOrNull(details['responseCode']);
    return asIntOrNull(details);
  }

  static PlayProduct? _product(Object? raw) {
    final map = asMap(raw);
    final id = asString(map['productId']);
    if (id.isEmpty) return null;
    return PlayProduct(
      productId: id,
      formattedPrice: asString(map['formattedPrice']),
      priceMicros: asInt(map['priceMicros']),
      currencyCode: asString(map['currencyCode']),
    );
  }

  static List<PlayPurchase> _purchases(Object? raw) => [
    for (final item in asList(raw))
      if (_purchase(item) case final purchase?) purchase,
  ];

  /// Null (dropped) when the map has no purchase token.
  static PlayPurchase? _purchase(Object? raw) {
    final map = asMap(raw);
    final token = asString(map['purchaseToken']);
    if (token.isEmpty) return null;
    return PlayPurchase(
      purchaseToken: token,
      productIds: [
        for (final id in asList(map['productIds']))
          if (asString(id).isNotEmpty) asString(id),
      ],
      purchaseState: switch (map['purchaseState']) {
        'purchased' => PlayPurchaseState.purchased,
        'pending' => PlayPurchaseState.pending,
        _ => PlayPurchaseState.unspecified,
      },
      orderId: asStringOrNull(map['orderId']),
      isAcknowledged: map['isAcknowledged'] == true,
      obfuscatedAccountId: asStringOrNull(map['obfuscatedAccountId']),
      obfuscatedProfileId: asStringOrNull(map['obfuscatedProfileId']),
    );
  }

  static PlayBillingEvent? _event(Object? raw) {
    final map = asMap(raw);
    switch (map['type']) {
      case 'purchases':
        return PlayPurchasesUpdated(
          responseCode: asInt(map['responseCode'], PlayResponseCode.error),
          purchases: _purchases(map['purchases']),
        );
      case 'userChoice':
        final token = asString(map['externalTransactionToken']);
        if (token.isEmpty) return null;
        return PlayUserChoiceSelected(
          externalTransactionToken: token,
          productIds: [
            for (final id in asList(map['productIds']))
              if (asString(id).isNotEmpty) asString(id),
          ],
        );
      default:
        return null;
    }
  }
}
