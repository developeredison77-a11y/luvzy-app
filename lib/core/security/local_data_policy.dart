abstract final class LocalDataPolicy {
  static const noRemoteServices = true;
  static const preferencesAreEncrypted = false;
  static const transactionBalancesAreAuthoritative = false;
  static const notice =
      'Demo data is stored locally and is not encrypted. Do not enter sensitive information.';
}
