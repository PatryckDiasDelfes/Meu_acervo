enum LibraryFailureKind { network, auth }

class LibraryFailure implements Exception {
  const LibraryFailure(this.message, {this.statusCode, this.kind});

  final String message;
  final int? statusCode;
  final LibraryFailureKind? kind;
}
