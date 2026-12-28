import 'package:equatable/equatable.dart';

import 'communication_settings.dart';

/// Which gate, if any, holds the account back from the member features.
enum AccountGate {
  /// Past every gate.
  active,

  /// Suspended or self-closed; signed in again into a restricted session.
  deactivated,

  /// An admin removed the verification (boy or girl).
  unverified,

  /// A girl waiting for the LUVZY team's verification.
  verificationPending,

  /// A verified girl who has not accepted the current Host Terms.
  hostTermsRequired,

  /// No confirmed date of birth yet; nothing opens until it is given.
  dateOfBirthRequired,

  /// The confirmed date of birth is under 18.
  ageRestricted,
}

/// The server's `age_check`: what the 18+ rule still asks of the account.
enum AgeCheck { none, required, restricted }

/// The server's `account_lock`: why the session is restricted, if it is.
enum AccountLock { none, deactivated, unverified }

/// A host's Host Terms & Conditions acceptance, as the server reports it.
class HostTermsStatus extends Equatable {
  const HostTermsStatus({
    required this.accepted,
    required this.currentVersion,
    this.acceptedVersion,
    this.acceptedAt,
  });

  /// True when the current version is accepted.
  final bool accepted;

  /// The version she must accept (server's `current_version`).
  final String currentVersion;

  /// The latest version she accepted, possibly an older one.
  final String? acceptedVersion;
  final DateTime? acceptedAt;

  @override
  List<Object?> get props => [
    accepted,
    currentVersion,
    acceptedVersion,
    acceptedAt,
  ];
}

/// The member's acceptance of the current Terms of Service and Community
/// Guidelines (`member_terms`).
class MemberTermsStatus extends Equatable {
  const MemberTermsStatus({
    required this.accepted,
    this.termsVersion = '',
    this.guidelinesVersion = '',
  });

  /// False only while the server says `required`.
  final bool accepted;

  /// The current versions, sent back on acceptance.
  final String termsVersion;
  final String guidelinesVersion;

  @override
  List<Object?> get props => [accepted, termsVersion, guidelinesVersion];
}

/// The signed-in member's account (`user` of the auth answers).
class Account extends Equatable {
  const Account({
    required this.id,
    required this.name,
    required this.role,
    this.email,
    this.city,
    this.photoUrl,
    this.dateOfBirth,
    this.notificationsEnabled = false,
    this.verificationPending = false,
    this.lock = AccountLock.none,
    this.ageCheck = AgeCheck.none,
    this.hostTerms,
    this.memberTerms,
    this.communication,
  });

  static const roleBoy = 'boy';
  static const roleGirl = 'girl';

  /// The city a new account starts with; the member can change it.
  static const defaultCity = 'Kochi';

  final int id;
  final String name;

  /// Account type from the backend: [roleBoy] or [roleGirl] (empty when the
  /// profile is missing).
  final String role;
  final String? email;
  final String? city;
  final String? photoUrl;
  final DateTime? dateOfBirth;
  final bool notificationsEnabled;

  /// A girl waiting for the team's verification.
  final bool verificationPending;

  /// Why the session is restricted ([AccountLock.none] when it is not).
  final AccountLock lock;

  final AgeCheck ageCheck;

  /// Hosts only; null for boys.
  final HostTermsStatus? hostTerms;

  /// Null when the server does not report it (treated as accepted).
  final MemberTermsStatus? memberTerms;

  /// The current Terms and Guidelines still have to be accepted.
  bool get memberTermsRequired {
    final terms = memberTerms;
    return terms != null && !terms.accepted;
  }

  /// How boys may reach her; girls only, null for boys.
  final CommunicationSettings? communication;

  bool get isGirl => role == roleGirl;

  /// She must accept the current Host Terms.
  bool get hostTermsRequired {
    final terms = hostTerms;
    return terms != null && !terms.accepted;
  }

  /// The gate that applies, in the backend's order: deactivated, unverified,
  /// waiting for verification, date of birth, Host Terms. An under-18 account
  /// is stopped before the two that could still be completed.
  AccountGate get gate {
    if (lock == AccountLock.deactivated) return AccountGate.deactivated;
    if (lock == AccountLock.unverified) return AccountGate.unverified;
    if (ageCheck == AgeCheck.restricted) return AccountGate.ageRestricted;
    if (verificationPending) return AccountGate.verificationPending;
    if (ageCheck == AgeCheck.required) return AccountGate.dateOfBirthRequired;
    if (hostTermsRequired) return AccountGate.hostTermsRequired;
    return AccountGate.active;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    role,
    email,
    city,
    photoUrl,
    dateOfBirth,
    notificationsEnabled,
    verificationPending,
    lock,
    ageCheck,
    hostTerms,
    memberTerms,
    communication,
  ];
}
