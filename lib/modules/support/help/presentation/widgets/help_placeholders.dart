import '../../../domain/entities/faq.dart';
import '../bloc/help_state.dart';

/// Layout-only content for the Help loading skeleton: the page draws its real
/// widgets with these topics and questions and a `PageSkeleton` paints them as
/// bones. Nothing here is ever shown as content; it gives text the length real
/// text has (topic labels, one-line questions).
abstract final class HelpPlaceholders {
  static const _questions = [
    'How do I change my profile photo?',
    'Why was my payment not completed?',
    'How do I report or block a member?',
  ];

  /// Three topics with three questions each, the first topic chosen as
  /// "All".
  static final loaded = HelpLoaded(
    FaqDocument(
      categories: [
        FaqCategory(id: 'p0', label: 'Account'),
        FaqCategory(id: 'p1', label: 'Coins and wallet'),
        FaqCategory(id: 'p2', label: 'Calls'),
      ],
      items: [
        for (var i = 0; i < 9; i++)
          FaqItem(
            id: 'placeholder-$i',
            categoryId: 'p${i ~/ 3}',
            question: _questions[i % 3],
            answer: '',
          ),
      ],
    ),
  );
}
