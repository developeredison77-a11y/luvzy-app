import '../entities/faq.dart';
import '../repositories/support_repository.dart';

/// The public Help & FAQ document.
class GetFaq {
  const GetFaq(this._repository);

  final SupportRepository _repository;

  Future<FaqDocument> call() => _repository.faq();
}
