import 'package:flutter/widgets.dart';

/// Video surfaces of an RTC engine. Kept apart from the domain
/// `RtcEngineGateway` because it returns Flutter widgets; the live call page
/// shows them when the running engine provides them.
abstract interface class RtcVideoViews {
  Widget localView();
  Widget remoteView({required int uid, required String channel});
}
