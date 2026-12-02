import 'package:equatable/equatable.dart';

sealed class HelpEvent extends Equatable {
  const HelpEvent();

  @override
  List<Object?> get props => [];
}

final class HelpStarted extends HelpEvent {
  const HelpStarted();
}

final class HelpRetried extends HelpEvent {
  const HelpRetried();
}

/// A topic chip; null shows every topic.
final class HelpCategorySelected extends HelpEvent {
  const HelpCategorySelected(this.categoryId);

  final String? categoryId;

  @override
  List<Object?> get props => [categoryId];
}

final class HelpQueryChanged extends HelpEvent {
  const HelpQueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}
