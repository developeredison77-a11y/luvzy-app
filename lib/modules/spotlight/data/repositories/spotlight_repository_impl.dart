import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/featured_member.dart';
import '../../domain/entities/spotlight_availability.dart';
import '../../domain/entities/spotlight_booking.dart';
import '../../domain/entities/spotlight_quote.dart';
import '../../domain/entities/spotlight_settings.dart';
import '../../domain/repositories/spotlight_repository.dart';
import '../datasources/spotlight_remote_data_source.dart';
import '../models/spotlight_models.dart';

class SpotlightRepositoryImpl implements SpotlightRepository {
  const SpotlightRepositoryImpl(this._remote, this._realtime);

  final SpotlightRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<SpotlightSettings> settings() => guardApi(() async {
    return SpotlightSettingsModel.fromJson(await _remote.settings());
  });

  @override
  Future<List<SpotlightDay>> availability({
    required String from,
    required String to,
  }) => guardApi(() async {
    final json = await _remote.availability(from: from, to: to);
    return [
      for (final raw in asList(json['data'])) SpotlightDayModel.fromJson(raw),
    ];
  });

  @override
  Future<SpotlightQuote> quote(List<String> dates) => guardApi(() async {
    return SpotlightQuoteModel.fromJson(await _remote.quote(dates));
  });

  @override
  Future<SpotlightBookingResult> book({
    required List<String> dates,
    required String idempotencyKey,
  }) => guardApi(() async {
    final json = await _remote.book(
      dates: dates,
      idempotencyKey: idempotencyKey,
    );
    return SpotlightBookingResult(
      booking: SpotlightBookingModel.fromJson(json['data']),
      walletBalance: asInt(json['wallet_balance']),
      message: asStringOrNull(json['message']),
    );
  });

  @override
  Future<List<SpotlightBooking>> bookings() => guardApi(() async {
    final json = await _remote.bookings();
    return [
      for (final raw in asList(json['data']))
        SpotlightBookingModel.fromJson(raw),
    ];
  });

  @override
  Future<FeaturedMember?> current() => guardApi(() async {
    return FeaturedMemberModel.fromJson((await _remote.current())['data']);
  });

  @override
  Stream<void> watchChanges() => _realtime.changesOf(const {
    RealtimeResource.spotlight,
    RealtimeResource.wallet,
    RealtimeResource.profile,
  });
}
