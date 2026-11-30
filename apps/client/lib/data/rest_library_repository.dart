import '../domain/library.dart';
import 'acervo_api.dart';

class RestLibraryRepository implements LibraryRepository {
  RestLibraryRepository(this.api);
  final AcervoApi api;

  @override
  Future<LibraryPage<Edition>> search(
    String query,
    Category? category,
    int offset,
  ) async {
    final response = await api.request(
      'catalog/editions',
      query: {
        'q': query,
        'offset': '$offset',
        if (category != null) 'category': category.name,
      },
    );
    return _page(response, decodeEdition);
  }

  @override
  Future<List<Acervo>> acervos() async {
    final response = await api.request('collection/acervos') as List<dynamic>;
    return response.map((item) {
      final data = item as Map<String, dynamic>;
      return Acervo(id: data['id'] as String, name: data['name'] as String);
    }).toList();
  }

  @override
  Future<void> createAcervo(String id, String name) async {
    await api.request('collection/acervos/$id', body: {'name': name});
  }

  @override
  Future<LibraryPage<Copy>> copies(
    String acervoId,
    Category? category,
    int offset,
  ) async {
    final response = await api.request(
      'collection/acervos/$acervoId/copies',
      query: {
        'offset': '$offset',
        if (category != null) 'category': category.name,
      },
    );
    return _page(
      response,
      (data) => Copy(
        id: data['id'] as String,
        ordinal: data['ordinal'] as int,
        quantity: data['quantity'] as int,
        edition: decodeEdition(data['edition'] as Map<String, dynamic>),
      ),
    );
  }

  @override
  Future<void> registerCopies(
    String acervoId,
    String id,
    String editionId,
    int quantity,
  ) async {
    await api.request(
      'collection/acervos/$acervoId/registrations/$id',
      body: {'editionId': editionId, 'quantity': quantity},
    );
  }

  LibraryPage<T> _page<T>(
    Object? response,
    T Function(Map<String, dynamic>) decode,
  ) {
    final data = response as Map<String, dynamic>;
    return LibraryPage(
      items: (data['items'] as List<dynamic>)
          .map((item) => decode(item as Map<String, dynamic>))
          .toList(),
      nextOffset: data['nextOffset'] as int?,
    );
  }

  static Edition decodeEdition(Map<String, dynamic> data) => Edition(
    id: data['id'] as String,
    title: data['title'] as String,
    workId: data['workId'] as String,
    category: Category.values.byName(data['category'] as String),
    label: data['label'] as String,
    publisher: data['publisher'] as String?,
    isbn: data['isbn'] as String?,
    isPrivate: data['isPrivate'] == true,
  );
}
