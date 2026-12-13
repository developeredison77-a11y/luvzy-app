import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/data/services/audio_route_policy.dart';

void main() {
  const headset = 0;
  const earpiece = 1;
  const speaker = 3;
  const bluetooth = 5;
  const usb = 6;

  test('a headset never counts as the loudspeaker', () {
    for (final route in [headset, 2, bluetooth, usb, 10]) {
      expect(AudioRoutePolicy.isHeadsetRoute(route), isTrue);
      expect(AudioRoutePolicy.isSpeakerRoute(route), isFalse);
    }
    expect(AudioRoutePolicy.isSpeakerRoute(speaker), isTrue);
    expect(AudioRoutePolicy.isHeadsetRoute(earpiece), isFalse);
  });

  test('headset connected: the sync after the join never forces speaker', () {
    final policy = AudioRoutePolicy(speakerWish: true); // video default
    policy.routeChanged(headset);
    expect(policy.headset, isTrue);
    expect(policy.mayApply(explicit: false), isFalse);
  });

  test('video default speaker is left to the default route after the join', () {
    final policy = AudioRoutePolicy(speakerWish: true);
    expect(policy.mayApply(explicit: false), isFalse);
  });

  test('audio default earpiece is still applied after the join', () {
    final policy = AudioRoutePolicy(speakerWish: false);
    expect(policy.mayApply(explicit: false), isTrue);
  });

  test('unplugging restores the wished route', () {
    final policy = AudioRoutePolicy(speakerWish: true);
    expect(policy.routeChanged(headset), isFalse);
    expect(policy.routeChanged(speaker), isTrue, reason: 'restore the wish');
    expect(policy.speakerWish, isTrue);
    expect(policy.headset, isFalse);
    expect(policy.mayApply(explicit: true), isTrue);
  });

  test('audio call unplug falls back to the earpiece wish', () {
    final policy = AudioRoutePolicy(speakerWish: false);
    policy.routeChanged(bluetooth);
    expect(policy.routeChanged(earpiece), isTrue);
    expect(policy.speakerWish, isFalse);
  });

  test('other route changes need no restore', () {
    final policy = AudioRoutePolicy(speakerWish: false);
    expect(policy.routeChanged(earpiece), isFalse);
    expect(policy.routeChanged(speaker), isFalse);
    expect(policy.routeChanged(headset), isFalse);
    expect(policy.routeChanged(headset), isFalse);
  });

  test('a tap over a headset is ignored and never forces speaker later', () {
    final policy = AudioRoutePolicy(speakerWish: false);
    policy.routeChanged(headset);
    expect(policy.choose(true), isFalse);
    expect(policy.speakerWish, isFalse);
    // Unplugged: the call type's default route comes back, not the ignored tap.
    expect(policy.routeChanged(earpiece), isTrue);
    expect(policy.speakerWish, isFalse);
    expect(policy.mayApply(explicit: false), isTrue);
  });

  test('a tap without a headset switches the loudspeaker and back', () {
    final policy = AudioRoutePolicy(speakerWish: false);
    expect(policy.choose(true), isTrue);
    expect(policy.speakerWish, isTrue);
    expect(policy.mayApply(explicit: true), isTrue);
    expect(policy.choose(false), isTrue);
    expect(policy.speakerWish, isFalse);
  });

  test('a tap over a headset leaves a video call default untouched', () {
    final policy = AudioRoutePolicy(speakerWish: true);
    policy.routeChanged(headset);
    expect(policy.choose(false), isFalse);
    expect(policy.routeChanged(earpiece), isTrue);
    expect(policy.speakerWish, isTrue);
  });

  test('a toggle made before the join is applied after it', () {
    final policy = AudioRoutePolicy(speakerWish: true)..choose(true);
    expect(policy.mayApply(explicit: false), isTrue);
  });
}
