/// Decides when the loudspeaker may be forced on the media engine. A headset
/// (wired, USB or Bluetooth) always wins over the loudspeaker: the engine
/// ignores `setEnableSpeakerphone` while one is in use, so a speaker tap over
/// a headset is dropped instead of being remembered.
///
/// Pure logic over Agora `AudioRoute` values: headset 0, earpiece 1,
/// headset without mic 2, speakerphone 3, loudspeaker 4, Bluetooth HFP 5,
/// USB 6, Bluetooth A2DP 10.
class AudioRoutePolicy {
  AudioRoutePolicy({required this.speakerWish});

  /// What the member wants: the call type's default (video speaker, audio
  /// earpiece), then their last explicit toggle.
  bool speakerWish;

  bool _touched = false;
  bool _headset = false;

  /// The audio currently plays through a headset.
  bool get headset => _headset;

  static bool isHeadsetRoute(int route) =>
      route == 0 || route == 2 || route == 5 || route == 6 || route == 10;

  static bool isSpeakerRoute(int route) => route == 3 || route == 4;

  /// The member tapped the speaker button. Returns false, and remembers
  /// nothing, while a headset plays the audio (the engine cannot move it to
  /// the loudspeaker, and the wish must not pop up after an unplug).
  bool choose(bool on) {
    if (_headset) return false;
    speakerWish = on;
    _touched = true;
    return true;
  }

  /// The OS moved the audio. Returns true when the headset just went away and
  /// the wished route has to be applied again.
  bool routeChanged(int route) {
    final wasHeadset = _headset;
    _headset = isHeadsetRoute(route);
    return wasHeadset && !_headset;
  }

  /// Whether `setEnableSpeakerphone(speakerWish)` may be called now.
  /// [explicit] is an accepted tap or a headset removal; anything else (the
  /// sync right after the join) never forces the loudspeaker over a headset
  /// and leaves the call type's default route alone unless the member
  /// changed it.
  bool mayApply({required bool explicit}) {
    if (explicit) return true;
    if (_headset) return false;
    return !speakerWish || _touched;
  }
}
