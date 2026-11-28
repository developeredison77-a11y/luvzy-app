import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/customer_api.dart';
import '../../../session/session_controller.dart';
import '../../data/profile_models.dart';
import '../../data/profile_repository.dart';
import '../../domain/entities/demo_state.dart';
import 'demo_controller.dart';

/// The signed-in member's own profile (null while signed out).
final myProfileProvider = AsyncNotifierProvider<MyProfileNotifier, MyProfile?>(
  MyProfileNotifier.new,
);

class MyProfileNotifier extends AsyncNotifier<MyProfile?> {
  @override
  Future<MyProfile?> build() async {
    final signedIn = ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    if (!signedIn) return null;
    return ref.read(profileRepositoryProvider).load();
  }

  Future<void> reload() async {
    state = const AsyncLoading<MyProfile?>().copyWithPrevious(state);
    state = await AsyncValue.guard(
      () => ref.read(profileRepositoryProvider).load(),
    );
  }

  /// Saves the editable fields. Throws [CustomerApiException] (with field
  /// errors) when the backend refuses them.
  Future<void> save({
    required DateTime dateOfBirth,
    required String city,
    required String bio,
    required String occupation,
    required List<String> interests,
  }) async {
    await ref
        .read(profileRepositoryProvider)
        .update(
          dateOfBirth: dateOfBirth,
          city: city,
          bio: bio,
          occupation: occupation,
          interests: interests,
        );
    final role = ref.read(sessionControllerProvider).user?.role;
    ref
        .read(demoControllerProvider.notifier)
        .syncAccount(role: role ?? DemoRole.boy, city: city);
    await reload();
  }

  /// Sets presence (girls choose; boys are always online server-side).
  /// Returns the server's message on failure, null on success.
  Future<String?> setOnline(bool online) async {
    final current = state.valueOrNull;
    if (current != null) state = AsyncData(current.copyWith(online: online));
    try {
      final applied = await ref
          .read(profileRepositoryProvider)
          .setPresence(online);
      final latest = state.valueOrNull;
      if (latest != null) state = AsyncData(latest.copyWith(online: applied));
      return null;
    } on CustomerApiException catch (error) {
      final latest = state.valueOrNull;
      if (latest != null) state = AsyncData(latest.copyWith(online: !online));
      return error.message;
    }
  }
}

/// Moderation state of the profile photo (approved, pending review, rejected).
final profilePhotoProvider =
    AsyncNotifierProvider<ProfilePhotoNotifier, ProfilePhotoStatus>(
      ProfilePhotoNotifier.new,
    );

class ProfilePhotoNotifier extends AsyncNotifier<ProfilePhotoStatus> {
  @override
  Future<ProfilePhotoStatus> build() async {
    final signedIn = ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    if (!signedIn) return const ProfilePhotoStatus();
    return ref.read(profileRepositoryProvider).photoStatus();
  }

  /// Uploads a new photo and returns the review outcome. Throws
  /// [CustomerApiException] when the server rejects the file.
  Future<PhotoReview> upload(ApiUpload file) async {
    final before = state.valueOrNull ?? const ProfilePhotoStatus();
    state = AsyncData(before.copyWith(uploading: true));
    final repository = ref.read(profileRepositoryProvider);
    try {
      final review = await repository.uploadPhoto(file);
      try {
        state = AsyncData(
          (await repository.photoStatus()).copyWith(review: review),
        );
      } on CustomerApiException {
        // The upload itself succeeded; show the outcome without the refresh.
        state = AsyncData(before.copyWith(review: review, uploading: false));
      }
      ref.invalidate(myProfileProvider);
      return review;
    } catch (_) {
      state = AsyncData(before.copyWith(uploading: false));
      rethrow;
    }
  }
}
