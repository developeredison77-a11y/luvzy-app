import '../../../../../core/text/text.dart';

/// The label of an interest the API stores in English; other values (set on
/// the website) are shown as stored.
String interestLabel(AppText l10n, String value) => switch (value) {
  'Travel' => l10n.authSetupInterestTravel,
  'Coffee' => l10n.authSetupInterestCoffee,
  'Music' => l10n.authSetupInterestMusic,
  'Art' => l10n.authSetupInterestArt,
  'Food' => l10n.authSetupInterestFood,
  'Books' => l10n.authSetupInterestBooks,
  'Fitness' => l10n.authSetupInterestFitness,
  _ => value,
};
