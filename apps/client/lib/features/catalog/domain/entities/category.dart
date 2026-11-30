enum Category {
  book('Livros', 'Livro'),
  manga('Mangás', 'Mangá'),
  comic('Quadrinhos', 'Quadrinho');

  const Category(this.plural, this.singular);

  final String plural;
  final String singular;
}
