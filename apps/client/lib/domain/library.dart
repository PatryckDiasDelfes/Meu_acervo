enum Category {
  book('Livros', 'Livro'),
  manga('Mangás', 'Mangá'),
  comic('Quadrinhos', 'Quadrinho');

  const Category(this.plural, this.singular);

  final String plural;
  final String singular;
}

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

class Acervo {
  const Acervo({required this.id, required this.name});

  final String id;
  final String name;
}

class Copy {
  const Copy({
    required this.id,
    required this.ordinal,
    required this.quantity,
    required this.edition,
  });

  final String id;
  final int ordinal;
  final int quantity;
  final Edition edition;
}

class LibraryPage<T> {
  const LibraryPage({required this.items, this.nextOffset});

  final List<T> items;
  final int? nextOffset;
}

abstract interface class LibraryRepository {
  Future<LibraryPage<Edition>> search(
    String query,
    Category? category,
    int offset,
  );
  Future<List<Acervo>> acervos();
  Future<void> createAcervo(String id, String name);
  Future<LibraryPage<Copy>> copies(
    String acervoId,
    Category? category,
    int offset,
  );
  Future<void> registerCopies(
    String acervoId,
    String id,
    String editionId,
    int quantity,
  );
}

enum LibraryFailureKind { network, auth }

class LibraryFailure implements Exception {
  const LibraryFailure(this.message, {this.statusCode, this.kind});

  final String message;
  final int? statusCode;
  final LibraryFailureKind? kind;
}
