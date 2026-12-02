import 'package:equatable/equatable.dart';

/// The member who shared a story.
class StoryAuthor extends Equatable {
  const StoryAuthor({
    required this.id,
    required this.name,
    this.age,
    this.city,
    this.photoUrl,
  });

  final int id;
  final String name;
  final int? age;
  final String? city;
  final String? photoUrl;

  @override
  List<Object?> get props => [id, name, age, city, photoUrl];
}
