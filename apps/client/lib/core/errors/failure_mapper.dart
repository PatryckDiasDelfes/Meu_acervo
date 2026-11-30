import 'dart:async';

import 'package:http/http.dart' as http;

import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';

AppFailure mapError(Object error) {
  if (error is AppFailure) return error;
  if (error is TimeoutException || error is http.ClientException) {
    return const NetworkFailure();
  }
  if (error is LibraryFailure) {
    final message = error.message;
    return switch (error.kind) {
      LibraryFailureKind.network => NetworkFailure(message),
      LibraryFailureKind.auth => AuthFailure(message),
      _ => switch (error.statusCode) {
        400 => ValidationFailure(message),
        401 => AuthFailure(message),
        403 => PermissionFailure(message),
        404 => NotFoundFailure(message),
        409 => ConflictFailure(message),
        _ => ServerFailure(message),
      },
    };
  }
  return const ServerFailure();
}
