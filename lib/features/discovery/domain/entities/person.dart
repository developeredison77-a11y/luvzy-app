import 'package:flutter/foundation.dart';

@immutable
class Person {
  const Person({
    required this.id,
    required this.name,
    required this.age,
    required this.city,
    required this.bio,
    required this.work,
    required this.interests,
    required this.portrait,
    required this.initial,
    required this.color,
    required this.distance,
  });

  final int id;
  final String name;
  final int age;
  final String city;
  final String bio;
  final String work;
  final List<String> interests;
  final String portrait;
  final String initial;
  final int color;
  final String distance;
}
