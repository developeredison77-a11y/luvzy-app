import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/faq.dart';

sealed class HelpState extends Equatable {
  const HelpState();

  @override
  List<Object?> get props => [];
}

final class HelpInitial extends HelpState {
  const HelpInitial();
}

final class HelpLoading extends HelpState {
  const HelpLoading();
}

final class HelpFailure extends HelpState {
  const HelpFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

final class HelpLoaded extends HelpState {
  const HelpLoaded(this.document, {this.categoryId, this.query = ''});

  final FaqDocument document;

  /// The chosen topic, or null for every topic.
  final String? categoryId;
  final String query;

  /// The questions for the chosen topic that match the search.
  List<FaqItem> get visibleItems {
    final needle = query.trim().toLowerCase();
    return [
      for (final item in document.items)
        if ((categoryId == null || item.categoryId == categoryId) &&
            item.matches(needle))
          item,
    ];
  }

  /// Topics that have a visible question, in the document's order.
  List<FaqCategory> get visibleCategories {
    final items = visibleItems;
    return [
      for (final category in document.categories)
        if (items.any((item) => item.categoryId == category.id)) category,
    ];
  }

  @override
  List<Object?> get props => [document, categoryId, query];
}
