class LibraryPage<T> {
  const LibraryPage({required this.items, this.nextOffset});

  final List<T> items;
  final int? nextOffset;
}
