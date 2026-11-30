sealed class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure([
    super.message = 'Sem conexão. Verifique sua internet.',
  ]);
}

final class AuthFailure extends AppFailure {
  const AuthFailure([super.message = 'Sessão expirada. Faça login novamente.']);
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure([super.message = 'Registro não encontrado.']);
}

final class PermissionFailure extends AppFailure {
  const PermissionFailure([
    super.message = 'Você não tem permissão para esta ação.',
  ]);
}

final class ServerFailure extends AppFailure {
  const ServerFailure([
    super.message = 'Erro interno. Tente novamente mais tarde.',
  ]);
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message);
}

final class ConflictFailure extends AppFailure {
  const ConflictFailure(super.message);
}
