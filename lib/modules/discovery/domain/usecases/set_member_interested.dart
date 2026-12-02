import '../entities/interaction.dart';
import '../entities/member_profile.dart';
import '../repositories/discovery_repository.dart';

/// One "interested" state, as on the website: showing interest saves a
/// `like` for a girl's profile and an `interest` for a boy's; withdrawing
/// removes both.
class SetMemberInterested {
  const SetMemberInterested(this._repository);

  final DiscoveryRepository _repository;

  /// [liked] and [interestSent] are the viewer's current state.
  Future<void> call(
    MemberProfile member, {
    required bool liked,
    required bool interestSent,
    required bool interested,
  }) async {
    if (interested) {
      await _repository.setInteraction(
        member.id,
        member.isGirl ? InteractionType.like : InteractionType.interest,
        true,
      );
      return;
    }
    if (interestSent) {
      await _repository.setInteraction(
        member.id,
        InteractionType.interest,
        false,
      );
    }
    if (liked) {
      await _repository.setInteraction(member.id, InteractionType.like, false);
    }
  }
}
