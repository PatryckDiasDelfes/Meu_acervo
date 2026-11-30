import 'package:meu_acervo/features/catalog/domain/entities/category.dart';

class Edition {
  const Edition({
    required this.id,
    required this.title,
    required this.workId,
    required this.category,
    required this.label,
    this.publisher,
    this.isbn,
    this.isPrivate = false,
  });

  final String id;
  final String title;
  final String workId;
  final Category category;
  final String label;
  final String? publisher;
  final String? isbn;
  final bool isPrivate;
}
