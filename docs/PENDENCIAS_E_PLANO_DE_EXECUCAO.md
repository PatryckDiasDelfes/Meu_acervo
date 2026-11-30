# Meu Acervo — Pendências e Plano de Execução

**Versão:** 1.0  
**Data:** 2026-11-30  
**Destinatário:** Agente de desenvolvimento (OpenAI Codex ou equivalente)  
**Repositório:** `meu-acervo/`  
**Stack:** Flutter 3.50.1 · NestJS · PostgreSQL · Supabase · GoRouter · Provider

---

## Como usar este documento

Leia tudo antes de começar qualquer tarefa.  
Cada seção tem uma prioridade (**ALTA**, **MÉDIA**, **BAIXA**), os arquivos afetados e os passos exatos de execução.  
Execute as tarefas na ordem em que aparecem — há dependências entre elas.  
Nunca altere comportamento de produto sem aprovação. Nunca altere migrações já aplicadas.  
Crie uma branch de trabalho para cada grupo de tarefas. Abra PR ao concluir.

---

## Estado atual do projeto

O projeto está na versão 0.9. Já existe:

- Backend NestJS com 10 módulos funcionais em `apps/api/src/`.
- 16 migrações SQL aplicadas em `supabase/migrations/`.
- Aplicativo Flutter com telas de acervo, leitura, social, empréstimos, mascote, premium e conta.
- Camadas `domain/`, `data/datasources/`, `data/repositories/` e `presentation/controllers/` criadas na refatoração recente.

O que ainda **não existe** ou está **incorreto** está detalhado abaixo.

---

## TAREFA 1 — Corrigir a paleta de cores (ALTA)

### Problema

O `main.dart` usa `Color(0xFF2457C5)` como cor primária e `Color(0xFFF7F3E8)` como fundo.  
A especificação aprovada (Documento 07, seção 8) define:

| Token | Valor aprovado |
|---|---|
| Verde principal | `#8FAD15` |
| Azul secundário | `#001489` |
| Creme terciário | `#F5F1E8` |

### O que fazer

**Passo 1.** Criar o arquivo `apps/client/lib/core/theme/app_colors.dart`:

```dart
import 'package:flutter/material.dart';

abstract final class AppColors {
  // Paleta aprovada — Documento 07, seção 8
  static const Color greenPrimary   = Color(0xFF8FAD15);
  static const Color blueSecondary  = Color(0xFF001489);
  static const Color creamTertiary  = Color(0xFFF5F1E8);

  // Superfícies derivadas (definir junto com o proprietário antes de usar)
  // Fundo claro: creamTertiary
  // Fundo escuro: a definir
  // Texto primário claro: Color(0xFF1A1A1A)
  // Texto primário escuro: Color(0xFFF0EDE4)
}
```

**Passo 2.** Criar `apps/client/lib/core/theme/app_theme.dart`:

```dart
import 'package:flutter/material.dart';
import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark()  => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: AppColors.greenPrimary,
      secondary: AppColors.blueSecondary,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colors,
      fontFamily: 'Space Grotesk',
      scaffoldBackgroundColor: brightness == Brightness.light
          ? AppColors.creamTertiary
          : colors.surface,
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
```

**Passo 3.** No `apps/client/lib/main.dart`, substituir a função `_theme()` local pelo uso de `AppTheme`:

```dart
// Remover a função _theme() existente no main.dart
// Substituir todas as ocorrências de _theme(Brightness.light) por AppTheme.light()
// Substituir todas as ocorrências de _theme(Brightness.dark) por AppTheme.dark()
// Adicionar o import: import 'core/theme/app_theme.dart';
```

**Passo 4.** Criar o diretório `apps/client/lib/core/` com a estrutura mínima:

```
apps/client/lib/core/
├── theme/
│   ├── app_colors.dart     ← criado no passo 1
│   └── app_theme.dart      ← criado no passo 2
└── config/
    └── app_config.dart     ← criado na Tarefa 2
```

**Verificação:** Rodar `flutter analyze` dentro de `apps/client/`. Nenhum erro novo deve aparecer.

---

## TAREFA 2 — Centralizar configuração de ambiente (ALTA)

### Problema

As variáveis de ambiente (`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `API_BASE_URL`) são lidas diretamente em `main.dart` via `String.fromEnvironment()`.  
O Documento 07, seção 7, exige que toda configuração alterável pelo desenvolvedor tenha localização centralizada e identificável. Não é permitido espalhar valores configuráveis por arquivos aleatórios.

### O que fazer

**Passo 1.** Criar `apps/client/lib/core/config/app_config.dart`:

```dart
abstract final class AppConfig {
  static const String supabaseUrl =
      String.fromEnvironment('SUPABASE_URL');
  static const String supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const String apiBaseUrl =
      String.fromEnvironment('API_BASE_URL');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabasePublishableKey.isNotEmpty &&
      apiBaseUrl.isNotEmpty;
}
```

**Passo 2.** No `main.dart`, substituir as leituras diretas de `String.fromEnvironment` pelo `AppConfig`:

```dart
// Remover:
// const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
// const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
// const api = String.fromEnvironment('API_BASE_URL');

// Substituir por:
// if (!AppConfig.isConfigured) { runApp(const SetupRequiredApp()); return; }
// await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabasePublishableKey);
// runApp(MeuAcervoApp(auth: Supabase.instance.client.auth, apiUrl: AppConfig.apiBaseUrl));

// Adicionar import: import 'core/config/app_config.dart';
```

**Verificação:** `flutter analyze` sem erros novos.

---

## TAREFA 3 — Centralizar tratamento de erros (MÉDIA)

### Problema

Cada controller tem seu próprio padrão de captura de erro. Não há tipo centralizado de falha nem padronização de mensagens ao usuário.  
O Documento 01, seção 12, exige padronização de erros de validação, autenticação, autorização, rede, persistência e serviços externos.

### O que fazer

**Passo 1.** Criar `apps/client/lib/core/errors/app_failure.dart`:

```dart
sealed class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure([super.message = 'Sem conexão. Verifique sua internet.']);
}

final class AuthFailure extends AppFailure {
  const AuthFailure([super.message = 'Sessão expirada. Faça login novamente.']);
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure([super.message = 'Registro não encontrado.']);
}

final class PermissionFailure extends AppFailure {
  const PermissionFailure([super.message = 'Você não tem permissão para esta ação.']);
}

final class ServerFailure extends AppFailure {
  const ServerFailure([super.message = 'Erro interno. Tente novamente mais tarde.']);
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message);
}

final class ConflictFailure extends AppFailure {
  const ConflictFailure(super.message);
}
```

**Passo 2.** Criar `apps/client/lib/core/errors/failure_mapper.dart` para converter erros da `AcervoApi` em `AppFailure`:

```dart
import '../../data/acervo_api.dart';
import 'app_failure.dart';

AppFailure mapError(Object error) {
  if (error is LibraryFailure) {
    final msg = error.message.toLowerCase();
    if (msg.contains('401') || msg.contains('autenti')) return const AuthFailure();
    if (msg.contains('403') || msg.contains('permissão')) return const PermissionFailure();
    if (msg.contains('404')) return const NotFoundFailure();
    if (msg.contains('409') || msg.contains('conflict')) return ConflictFailure(error.message);
    if (msg.contains('rede') || msg.contains('socket') || msg.contains('timeout')) return const NetworkFailure();
    return ServerFailure(error.message);
  }
  if (error is NetworkFailure || error is AuthFailure) return error as AppFailure;
  return ServerFailure(error.toString());
}
```

**Passo 3.** Atualizar os repositórios em `apps/client/lib/data/repositories/` para usar `mapError` em vez de `_mapError` local:

- Em cada `rest_*.dart`, substituir o método `_mapError(Object e)` por `import '../../core/errors/failure_mapper.dart'` e usar `mapError(e)`.
- Substituir `throw ReadingFailure(...)`, `throw SocialFailure(...)` etc. por `throw mapError(e)`.

**Verificação:** `flutter analyze` sem erros.

---

## TAREFA 4 — Criar use cases de domínio (MÉDIA)

### Problema

O `domain/` tem entidades e contratos de repositório, mas nenhum use case.  
O Documento 07, seção 3.2, exige `domain/usecases/` com casos de uso que encapsulam regras de negócio.  
Os controllers atualmente chamam repositórios diretamente — para operações simples isso é aceitável, mas as operações compostas (ex: marcar capítulo + atualizar paginômetro) precisam de um use case.

### O que fazer

**Passo 1.** Criar a pasta `apps/client/lib/domain/usecases/`.

**Passo 2.** Criar um use case por operação composta. Exemplo para leitura:

Arquivo `apps/client/lib/domain/usecases/mark_chapters_usecase.dart`:

```dart
import '../reading.dart';

class MarkChaptersUseCase {
  const MarkChaptersUseCase(this._repository);
  final ReadingRepository _repository;

  Future<ReadingPages> call({
    required String workId,
    required List<String> chapterIds,
    required bool read,
    required String day,
  }) async {
    await _repository.markChapters(workId, chapterIds, read, day);
    return _repository.loadPages(day);
  }
}
```

**Passo 3.** Criar use cases para as seguintes operações que hoje estão nos controllers:

| Use case | Arquivo | O que faz |
|---|---|---|
| `MarkChaptersUseCase` | `mark_chapters_usecase.dart` | Marca capítulos e recarrega paginômetro |
| `MarkVolumeUseCase` | `mark_volume_usecase.dart` | Marca volume e recarrega paginômetro |
| `RegisterManualPagesUseCase` | `register_manual_pages_usecase.dart` | Registra páginas manuais e recarrega |
| `CreateLoanUseCase` | `create_loan_usecase.dart` | Valida e cria empréstimo |
| `UpdateLoanStateUseCase` | `update_loan_state_usecase.dart` | Atualiza estado e recarrega lista |

**Passo 4.** Atualizar os controllers para usar os use cases em vez de chamar o repositório diretamente nas operações compostas.

**Regra:** Use cases recebem o repositório no construtor. Não instanciam nada internamente. Não dependem de Flutter.

**Verificação:** `flutter analyze`. Executar `flutter test` — os testes existentes não devem quebrar.

---

## TAREFA 5 — Reorganizar lib/ pela estrutura por features (BAIXA)

### Problema

O Documento 07, seção 3, define uma estrutura por features:

```
lib/
├── core/
├── shared/
└── features/
    ├── auth/
    ├── catalog/
    ├── collection/
    ├── reading/
    ├── loans/
    ├── social/
    └── ...
```

O projeto atual tem tudo misturado em `presentation/`, `domain/` e `data/` globais.

### O que fazer

**Importante:** Esta é uma refatoração estrutural grande. Executar **em branch separada**. Não misturar com outras tarefas.

**Passo 1.** Criar a estrutura de diretórios:

```
apps/client/lib/
├── core/                    ← já criado nas Tarefas 1 e 2
│   ├── config/
│   ├── errors/
│   └── theme/
├── shared/
│   └── widgets/             ← componentes reutilizáveis entre features
└── features/
    ├── auth/
    │   └── presentation/
    │       └── pages/
    │           ├── sign_in_page.dart
    │           └── recovery_page.dart
    ├── account/
    │   └── presentation/
    │       └── pages/
    │           └── account_page.dart
    ├── catalog/
    │   ├── data/
    │   │   ├── datasources/
    │   │   └── repositories/
    │   └── domain/
    │       ├── entities/    ← mover Edition, Category, Work de library.dart
    │       ├── repositories/
    │       └── usecases/
    ├── collection/
    │   ├── data/
    │   └── domain/
    │       └── entities/    ← mover Acervo, Copy de library.dart
    ├── reading/
    │   ├── data/
    │   │   ├── datasources/ ← mover reading_remote_datasource.dart
    │   │   └── repositories/ ← mover rest_reading_repository.dart
    │   ├── domain/
    │   │   ├── entities/    ← mover reading.dart
    │   │   ├── repositories/ ← mover ReadingRepository de reading.dart
    │   │   └── usecases/   ← mover use cases criados na Tarefa 4
    │   └── presentation/
    │       ├── controllers/ ← mover reading_controller.dart
    │       └── pages/       ← mover reading_page.dart
    ├── loans/
    │   ├── data/
    │   ├── domain/
    │   │   └── entities/    ← mover organization.dart (Loan, Shelf, etc.)
    │   └── presentation/
    │       ├── controllers/ ← mover organization_controller.dart
    │       └── pages/       ← extrair LoansPage de organization_pages.dart
    ├── mascots/
    │   └── presentation/
    │       └── pages/       ← extrair MascotPage de organization_pages.dart
    ├── social/
    │   ├── data/
    │   ├── domain/
    │   └── presentation/
    │       ├── controllers/
    │       └── pages/
    ├── contributions/
    │   ├── data/
    │   ├── domain/
    │   └── presentation/
    │       └── pages/
    └── premium/
        └── presentation/
            └── pages/
                ├── premium_page.dart
                └── premium_admin_page.dart
```

**Passo 2.** Mover cada arquivo para sua nova localização. Atualizar todos os imports afetados.

**Passo 3.** Dividir os arquivos que contêm múltiplas responsabilidades:
- `organization_pages.dart` → `LoansPage` vai para `features/loans/presentation/pages/loans_page.dart`, `MascotPage` vai para `features/mascots/presentation/pages/mascot_page.dart`, `CopyActionsDialog` vai para `features/collection/presentation/widgets/copy_actions_dialog.dart`.
- `library.dart` → dividir em entidades por feature: `Edition` e `Category` em `features/catalog/domain/entities/`, `Acervo` e `Copy` em `features/collection/domain/entities/`, `LibraryFailure` em `core/errors/`.

**Passo 4.** Atualizar `main.dart` com os novos imports.

**Verificação:** `flutter analyze` sem erros. `flutter build web --dart-define=...` deve compilar.

---

## TAREFA 6 — Criar testes unitários (MÉDIA)

### Problema

Existe apenas o `test/widget_test.dart` padrão, que não testa nada do projeto.  
O Documento 06, seção 7, e o Documento 07, seção 12, exigem testes unitários, de widget, de integração e de RLS.

### O que fazer

**Passo 1.** Adicionar dependências de teste ao `apps/client/pubspec.yaml`:

```yaml
dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
  mockito: ^5.4.5
  build_runner: ^2.4.9
```

**Passo 2.** Criar a estrutura de testes espelhando a estrutura de lib:

```
apps/client/test/
├── domain/
│   ├── reading_test.dart
│   ├── organization_test.dart
│   └── social_test.dart
├── data/
│   ├── repositories/
│   │   ├── rest_reading_repository_test.dart
│   │   └── rest_social_repository_test.dart
└── presentation/
    └── controllers/
        ├── reading_controller_test.dart
        └── social_controller_test.dart
```

**Passo 3.** Para cada repositório, criar um mock com `@GenerateMocks` do mockito e testar:
- Que o método retorna a entidade correta quando o datasource retorna JSON válido.
- Que o método lança a falha correta quando o datasource lança exceção.

Exemplo mínimo para `rest_reading_repository_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/data/datasources/reading_remote_datasource.dart';
import 'package:meu_acervo/data/repositories/rest_reading_repository.dart';
import 'package:meu_acervo/domain/reading.dart';

import 'rest_reading_repository_test.mocks.dart';

@GenerateMocks([ReadingRemoteDataSource])
void main() {
  late MockReadingRemoteDataSource mockDataSource;
  late RestReadingRepository repository;

  setUp(() {
    mockDataSource = MockReadingRemoteDataSource();
    repository = RestReadingRepository(mockDataSource);
  });

  group('loadPages', () {
    test('retorna ReadingPages quando datasource retorna dados válidos', () async {
      when(mockDataSource.loadPages(any)).thenAnswer((_) async => {
        'today': 42,
        'goal': 100,
        'manualToday': null,
        'dailyTotal': false,
      });

      final result = await repository.loadPages('2026-11-30');

      expect(result.today, 42);
      expect(result.goal, 100);
      expect(result.dailyTotal, false);
    });

    test('lança ReadingFailure quando datasource falha', () async {
      when(mockDataSource.loadPages(any)).thenThrow(Exception('erro de rede'));

      expect(() => repository.loadPages('2026-11-30'), throwsA(isA<ReadingFailure>()));
    });
  });
}
```

**Passo 4.** Rodar `dart run build_runner build` para gerar os mocks.

**Passo 5.** Rodar `flutter test` — todos os testes devem passar.

**Prioridade de cobertura:** ReadingRepository, SocialRepository, ReadingController, LibraryController.

---

## TAREFA 7 — Criar migrações SQL faltantes (ALTA)

### Problema

O Documento 08 (Modelo ER) define entidades que não existem nas 16 migrações atuais.

As seguintes tabelas estão no modelo ER mas **não foram criadas**:

| Tabela | Schema | Descrição |
|---|---|---|
| `reading_notes` | `reading` | Anotações de leitura, privadas por padrão |
| `item_condition_history` | `collection` | Histórico de conservação de exemplares |
| `acquisition_history` | `collection` | Histórico de aquisição |
| `loan_disputes` | `loans` | Contestações de empréstimo com estado, motivo e resolução |
| `loan_receipts` | `loans` | Versões de comprovantes por empréstimo |
| `audit_logs` | `system` | Log de operações críticas e administrativas |
| `valuation_sources` | `system` | Fontes de valorização de exemplares |
| `item_valuations` | `collection` | Estimativas de valor por exemplar |
| `mascot_item_catalog` | `gamification` | Catálogo de itens para mascotes |
| `mascot_inventory` | `gamification` | Inventário de itens por mascote |
| `mascot_consumptions` | `gamification` | Histórico de consumo de itens |
| `catalog_change_suggestions` | `catalog` | Sugestões de correção do catálogo (substitui/complementa contributions) |
| `user_interests` | `system` | Associação usuário-interesses |
| `profile_preferences` | `system` | Preferências de interface |
| `user_privacy_settings` | `system` | Configurações de privacidade |

### O que fazer

**Regra:** Nunca editar migrações já aplicadas. Criar novos arquivos com timestamp sequencial.

**Passo 1.** Criar `supabase/migrations/20261130001600_reading_notes.sql`:

```sql
create table reading.reading_notes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  work_id uuid not null references catalog.works(id),
  cycle_number integer,
  page_reference integer,
  chapter_reference text,
  content text not null check (length(btrim(content)) > 0),
  visibility text not null default 'private' check (visibility in ('private')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index reading_notes_owner_work on reading.reading_notes(owner_id, work_id);

alter table reading.reading_notes enable row level security;

create policy own_reading_notes on reading.reading_notes to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

grant select, insert, update, delete on reading.reading_notes to meu_acervo_api;
```

**Passo 2.** Criar `supabase/migrations/20261130001700_audit_logs.sql`:

```sql
grant usage on schema system to meu_acervo_api;

create table system.audit_logs (
  id uuid primary key default gen_random_uuid(),
  account_id uuid,
  operation text not null,
  entity text not null,
  entity_id text,
  details jsonb,
  occurred_at timestamptz not null default now()
);

create index audit_logs_account on system.audit_logs(account_id, occurred_at desc);
create index audit_logs_entity on system.audit_logs(entity, entity_id);

alter table system.audit_logs enable row level security;
-- Usuários comuns não consultam audit_logs.
-- Apenas service role tem acesso via backend privilegiado.
-- Nenhuma política pública é criada intencionalmente.

-- Função auxiliar para registrar operação (chamada por funções transacionais)
create function system.log_operation(
  p_account_id uuid,
  p_operation text,
  p_entity text,
  p_entity_id text default null,
  p_details jsonb default null
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into system.audit_logs(account_id, operation, entity, entity_id, details)
  values (p_account_id, p_operation, p_entity, p_entity_id, p_details);
end;
$$;
revoke all on function system.log_operation(uuid, text, text, text, jsonb) from public;
grant execute on function system.log_operation(uuid, text, text, text, jsonb) to meu_acervo_api;
```

**Passo 3.** Criar `supabase/migrations/20261130001800_item_history.sql`:

```sql
create table collection.item_condition_history (
  id uuid primary key default gen_random_uuid(),
  copy_id uuid not null,
  owner_id uuid not null,
  condition text not null,
  note text,
  recorded_at timestamptz not null default now(),
  foreign key (copy_id, owner_id) references collection.copies(id, owner_id)
);

create index item_condition_copy on collection.item_condition_history(copy_id, recorded_at desc);
alter table collection.item_condition_history enable row level security;
create policy own_condition_history on collection.item_condition_history to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on collection.item_condition_history to meu_acervo_api;

create table collection.acquisition_history (
  id uuid primary key default gen_random_uuid(),
  copy_id uuid not null,
  owner_id uuid not null,
  origin text,
  paid_value numeric(12,2),
  acquired_at date,
  note text,
  recorded_at timestamptz not null default now(),
  foreign key (copy_id, owner_id) references collection.copies(id, owner_id)
);

create index acquisition_history_copy on collection.acquisition_history(copy_id, recorded_at desc);
alter table collection.acquisition_history enable row level security;
create policy own_acquisition_history on collection.acquisition_history to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on collection.acquisition_history to meu_acervo_api;
```

**Passo 4.** Criar `supabase/migrations/20261130001900_loan_disputes.sql`:

```sql
create table loans.loan_disputes (
  id uuid primary key default gen_random_uuid(),
  loan_id uuid not null references loans.loans(id),
  raised_by uuid not null,
  reason text not null check (length(btrim(reason)) > 0),
  state text not null default 'open' check (state in ('open', 'resolved', 'dismissed')),
  resolution text,
  resolved_by uuid,
  raised_at timestamptz not null default now(),
  resolved_at timestamptz
);

create index loan_disputes_loan on loans.loan_disputes(loan_id);
alter table loans.loan_disputes enable row level security;

-- Participantes do empréstimo podem ver a disputa
create policy read_own_disputes on loans.loan_disputes for select to meu_acervo_api
  using (
    exists (
      select 1 from loans.loans l
      where l.id = loan_id
        and nullif(current_setting('meu_acervo.account_id', true), '')::uuid in (l.owner_id, l.borrower_id)
    )
  );

-- Apenas participantes podem abrir disputa
create policy create_dispute on loans.loan_disputes for insert to meu_acervo_api
  with check (
    raised_by = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
    and exists (
      select 1 from loans.loans l
      where l.id = loan_id
        and nullif(current_setting('meu_acervo.account_id', true), '')::uuid in (l.owner_id, l.borrower_id)
    )
  );

grant select, insert on loans.loan_disputes to meu_acervo_api;

create table loans.loan_receipts (
  id uuid primary key default gen_random_uuid(),
  loan_id uuid not null references loans.loans(id),
  owner_id uuid not null,
  version integer not null default 1,
  content jsonb not null,
  generated_at timestamptz not null default now()
);

create index loan_receipts_loan on loans.loan_receipts(loan_id, version desc);
alter table loans.loan_receipts enable row level security;
create policy own_loan_receipts on loans.loan_receipts for select to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on loans.loan_receipts to meu_acervo_api;
```

**Passo 5.** Criar `supabase/migrations/20261130002000_valuations.sql`:

```sql
create table collection.item_valuations (
  id uuid primary key default gen_random_uuid(),
  copy_id uuid not null,
  owner_id uuid not null,
  min_value numeric(12,2),
  avg_value numeric(12,2),
  max_value numeric(12,2),
  condition text,
  source text,
  status text not null default 'ok' check (status in ('ok', 'failed', 'pending')),
  queried_at timestamptz not null default now(),
  foreign key (copy_id, owner_id) references collection.copies(id, owner_id)
);

create index item_valuations_copy on collection.item_valuations(copy_id, queried_at desc);
alter table collection.item_valuations enable row level security;
create policy own_valuations on collection.item_valuations to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert on collection.item_valuations to meu_acervo_api;
```

**Passo 6.** Criar `supabase/migrations/20261130002100_user_profile_tables.sql`:

```sql
create table system.user_privacy_settings (
  owner_id uuid primary key default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  profile_public boolean not null default false,
  collection_public boolean not null default false,
  reading_history_public boolean not null default false,
  feed_public boolean not null default false,
  reviews_public boolean not null default false,
  updated_at timestamptz not null default now()
);

alter table system.user_privacy_settings enable row level security;
create policy own_privacy on system.user_privacy_settings to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert, update on system.user_privacy_settings to meu_acervo_api;

create table system.user_interests (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  genre text not null,
  primary key (owner_id, genre)
);

alter table system.user_interests enable row level security;
create policy own_interests on system.user_interests to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
grant select, insert, delete on system.user_interests to meu_acervo_api;
```

**Verificação de cada migração:** Aplicar em banco local com `supabase db reset` e verificar que não há erros. Nunca aplicar em produção sem passar por desenvolvimento e homologação.

---

## TAREFA 8 — Criar funções transacionais no banco (ALTA)

### Problema

O Documento 10, seção 5, exige funções transacionais para operações críticas. As migrações existentes têm triggers e funções auxiliares, mas não as funções de negócio que a API deve chamar para operações compostas.

### O que fazer

Criar `supabase/migrations/20261130002200_transactional_functions.sql`:

**Função 1 — Criar empréstimo com validação:**

```sql
create function loans.create_loan(
  p_loan_id uuid,
  p_copy_id uuid,
  p_borrower_id uuid,
  p_title text,
  p_edition text,
  p_due_at timestamptz default null
) returns loans.loans
language plpgsql security definer set search_path = '' as $$
declare
  v_owner_id uuid := nullif(pg_catalog.current_setting('meu_acervo.account_id', true), '')::uuid;
  v_loan loans.loans;
begin
  -- Verificar que o exemplar pertence ao chamador
  if not exists (
    select 1 from collection.copies c
    where c.id = p_copy_id and c.owner_id = v_owner_id
  ) then
    raise exception 'Exemplar não encontrado ou não pertence a esta conta.' using errcode = 'P0001';
  end if;

  -- Verificar que não há empréstimo ativo
  if exists (
    select 1 from loans.loans l
    where l.copy_id = p_copy_id
      and l.state not in ('returned', 'cancelled')
  ) then
    raise exception 'Este exemplar já possui um empréstimo ativo.' using errcode = 'P0002';
  end if;

  -- Verificar que o prazo é futuro
  if p_due_at is not null and p_due_at <= pg_catalog.now() then
    raise exception 'O prazo deve ser uma data futura.' using errcode = 'P0003';
  end if;

  insert into loans.loans(id, owner_id, borrower_id, copy_id, title, edition, due_at)
  values (p_loan_id, v_owner_id, p_borrower_id, p_copy_id, p_title, p_edition, p_due_at)
  returning * into v_loan;

  perform system.log_operation(v_owner_id, 'create_loan', 'loans', p_loan_id::text,
    jsonb_build_object('borrower_id', p_borrower_id, 'copy_id', p_copy_id));

  return v_loan;
end;
$$;

revoke all on function loans.create_loan(uuid, uuid, uuid, text, text, timestamptz) from public;
grant execute on function loans.create_loan(uuid, uuid, uuid, text, text, timestamptz) to meu_acervo_api;
```

**Função 2 — Atualizar estado do empréstimo com validação de papel:**

```sql
create function loans.update_loan_state(
  p_loan_id uuid,
  p_action text
) returns loans.loans
language plpgsql security definer set search_path = '' as $$
declare
  v_account uuid := nullif(pg_catalog.current_setting('meu_acervo.account_id', true), '')::uuid;
  v_loan loans.loans;
  v_new_state text;
begin
  select * into v_loan from loans.loans where id = p_loan_id
    and v_account in (owner_id, borrower_id)
  for update;

  if not found then
    raise exception 'Empréstimo não encontrado.' using errcode = 'P0004';
  end if;

  v_new_state := case p_action
    when 'received'              then 'borrowed'
    when 'request_return'        then 'return_requested'
    when 'confirm_return'        then 'returned'
    when 'request_cancellation'  then 'cancel_requested'
    when 'confirm_cancellation'  then 'cancelled'
    else null
  end;

  if v_new_state is null then
    raise exception 'Ação inválida: %.', p_action using errcode = 'P0005';
  end if;

  -- Validar que a ação é permitida para este participante e estado
  if p_action = 'received' and (v_loan.state <> 'pending_receipt' or v_account <> v_loan.borrower_id) then
    raise exception 'Apenas o destinatário pode confirmar o recebimento.' using errcode = 'P0006';
  end if;
  if p_action = 'confirm_return' and (v_loan.state <> 'return_requested' or v_account <> v_loan.owner_id) then
    raise exception 'Apenas o proprietário pode confirmar a devolução.' using errcode = 'P0006';
  end if;
  if p_action = 'request_return' and (v_loan.state <> 'borrowed' or v_account <> v_loan.borrower_id) then
    raise exception 'Apenas o destinatário pode solicitar a devolução.' using errcode = 'P0006';
  end if;
  if p_action = 'request_cancellation' and (v_loan.state <> 'pending_receipt' or v_account <> v_loan.owner_id) then
    raise exception 'Cancelamento permitido apenas antes do recebimento, pelo proprietário.' using errcode = 'P0006';
  end if;
  if p_action = 'confirm_cancellation' and (v_loan.state <> 'cancel_requested' or v_account <> v_loan.borrower_id) then
    raise exception 'Apenas o destinatário confirma o cancelamento.' using errcode = 'P0006';
  end if;

  update loans.loans set state = v_new_state, changed_at = pg_catalog.now()
  where id = p_loan_id
  returning * into v_loan;

  perform system.log_operation(v_account, 'update_loan_state', 'loans', p_loan_id::text,
    jsonb_build_object('action', p_action, 'new_state', v_new_state));

  return v_loan;
end;
$$;

revoke all on function loans.update_loan_state(uuid, text) from public;
grant execute on function loans.update_loan_state(uuid, text) to meu_acervo_api;
```

**Função 3 — Excluir conta com limpeza:**

```sql
create or replace function system.erase_current_account() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_owner uuid := nullif(pg_catalog.current_setting('meu_acervo.account_id', true), '')::uuid;
begin
  if v_owner is null then
    raise exception 'Conta não identificada.' using errcode = 'P0007';
  end if;

  -- Bloquear se há empréstimos ativos como proprietário
  if exists (
    select 1 from loans.loans
    where owner_id = v_owner and state not in ('returned', 'cancelled')
  ) then
    raise exception 'Existem empréstimos ativos. Resolva-os antes de excluir a conta.' using errcode = 'P0008';
  end if;

  -- Registrar antes de excluir
  perform system.log_operation(v_owner, 'account_deletion', 'accounts', v_owner::text, null);

  -- Excluir dados pessoais (a ordem importa por FK)
  delete from reading.reading_notes where owner_id = v_owner;
  delete from system.user_privacy_settings where owner_id = v_owner;
  delete from system.user_interests where owner_id = v_owner;
  delete from system.account_deletion_requests where owner_id = v_owner;

  -- Registrar solicitação de exclusão no Auth (completada pelo backend via service role)
  insert into system.account_deletion_requests(owner_id) values (v_owner)
  on conflict (owner_id) do nothing;
end;
$$;
```

**Verificação:** Testar cada função com `select` direto no SQL editor do Supabase local, simulando erros e caminhos de sucesso.

---

## TAREFA 9 — Atualizar a API NestJS para usar as funções transacionais (ALTA)

### Problema

O módulo `organization.module.ts` chama `INSERT INTO loans.loans` diretamente via SQL.  
Com a Tarefa 8, as funções transacionais `loans.create_loan` e `loans.update_loan_state` devem ser usadas no lugar dos INSERTs e UPDATEs diretos, pois elas validam permissões, estado e geram auditoria.

### O que fazer

**Passo 1.** No arquivo `apps/api/src/organization/organization.module.ts`, localizar o método que cria empréstimos (geralmente um `INSERT INTO loans.loans`).

**Passo 2.** Substituir o INSERT direto por uma chamada à função:

```typescript
// Antes (exemplo):
// await db.query(`INSERT INTO loans.loans(id, owner_id, borrower_id, ...) VALUES ($1, $2, $3, ...)`, [...])

// Depois:
await db.query(
  `SELECT * FROM loans.create_loan($1, $2, $3, $4, $5, $6)`,
  [loanId, copyId, borrowerId, title, edition, dueAt ?? null]
);
```

**Passo 3.** Localizar o método que atualiza o estado do empréstimo e substituir o UPDATE direto:

```typescript
// Antes:
// await db.query(`UPDATE loans.loans SET state = $1 WHERE id = $2`, [newState, loanId])

// Depois:
await db.query(
  `SELECT * FROM loans.update_loan_state($1, $2)`,
  [loanId, action]
);
```

**Passo 4.** Atualizar o módulo de conta (`account.module.ts`) para chamar `system.erase_current_account()` em vez de operações de exclusão espalhadas:

```typescript
await db.query(`SELECT system.erase_current_account()`);
```

**Verificação:** Rodar os testes de integração existentes em `apps/api/test/`. Verificar que empréstimo duplicado no mesmo exemplar retorna erro 409.

---

## TAREFA 10 — Exportar e versionar o contrato OpenAPI (MÉDIA)

### Problema

O script `apps/api/src/export-openapi.ts` existe mas o arquivo gerado não está em `docs/api/`.  
O Documento 01, seção 7.3, exige que o contrato OpenAPI seja mantido atualizado.

### O que fazer

**Passo 1.** Executar o export:

```bash
cd apps/api
npx ts-node src/export-openapi.ts
```

**Passo 2.** Criar a pasta `docs/api/` e mover o arquivo gerado para lá:

```bash
mkdir -p docs/api
mv openapi.json docs/api/openapi.json
```

**Passo 3.** Adicionar ao `.github/workflows/ci.yml` um passo que valida que o contrato está atualizado:

```yaml
- name: Verificar OpenAPI atualizado
  run: |
    cd apps/api
    npx ts-node src/export-openapi.ts
    diff docs/api/openapi.json openapi.json || (echo "OpenAPI desatualizado. Rode o export e commite o arquivo." && exit 1)
```

**Verificação:** O arquivo `docs/api/openapi.json` deve existir no repositório e ser gerado deterministicamente.

---

## TAREFA 11 — Separar módulos da API em arquivos por camada (BAIXA)

### Problema

Cada módulo NestJS (`billing.module.ts`, `organization.module.ts` etc.) concentra controller, service, DTOs e repositório em um único arquivo de até 446 linhas.  
O Documento 01, seção 8.2, exige separação por responsabilidade para facilitar testes e manutenção.

### O que fazer

**Esta tarefa deve ser feita módulo por módulo, em branches separadas.**  
Começar pelo módulo mais simples (`catalog`) antes de atacar o maior (`billing`).

Para cada módulo, seguir este padrão de separação:

```
apps/api/src/<modulo>/
├── <modulo>.module.ts         ← só o @Module() com imports e providers
├── <modulo>.controller.ts     ← @Controller com @Get/@Post/@Put/@Delete
├── <modulo>.service.ts        ← lógica de negócio e chamadas ao banco
├── dto/
│   ├── create-<entidade>.dto.ts
│   └── update-<entidade>.dto.ts
└── <modulo>.module.spec.ts    ← testes do módulo
```

**Passos para cada módulo:**

1. Criar `<modulo>.controller.ts` movendo os decoradores `@Get`, `@Post`, `@Put`, `@Delete` e os métodos correspondentes do `.module.ts`.
2. Criar `<modulo>.service.ts` movendo os métodos que fazem queries ao banco.
3. Criar os DTOs em `dto/` extraindo as classes com `@IsString()`, `@IsUUID()` etc. do arquivo atual.
4. Atualizar `<modulo>.module.ts` para importar e declarar os novos arquivos.
5. Verificar que `flutter analyze` e `npm run build` passam sem erros.

**Ordem sugerida:** `catalog` → `account` → `portability` → `collection` → `reading` → `social` → `covers` → `contributions` → `organization` → `billing`.

---

## TAREFA 12 — Documentar ADRs (decisões arquiteturais) (MÉDIA)

### Problema

O Prompt Mestre e o Documento 01 exigem registro formal de decisões arquiteturais (ADRs).  
Não existe nenhum arquivo de decisão no repositório.

### O que fazer

**Passo 1.** Criar a pasta `docs/decisions/`.

**Passo 2.** Criar `docs/decisions/ADR-001-stack-flutter-nestjs.md`:

```markdown
# ADR-001 — Stack Flutter + NestJS + Supabase

**Data:** 2026-11-27  
**Status:** Aprovado

## Decisão
Flutter para mobile e web. NestJS como API REST. Supabase para autenticação, banco PostgreSQL e storage.

## Motivação
Flutter permite compartilhamento de código entre mobile e web. NestJS oferece estrutura modular em TypeScript. Supabase reduz infraestrutura gerenciada.

## Consequências
- Necessário Flutter 3.50.1 e Node 24.x.
- Supabase como ponto único de falha para auth e banco.
- RLS no PostgreSQL como camada de autorização adicional.
```

**Passo 3.** Criar `docs/decisions/ADR-002-provider-vs-riverpod.md`:

```markdown
# ADR-002 — Gerenciamento de estado: Provider (atual) vs Riverpod (proposto)

**Data:** 2026-11-30  
**Status:** PENDENTE DE APROVAÇÃO DO PROPRIETÁRIO

## Situação atual
O projeto usa Provider ^6.1.5. Todos os controllers estendem ChangeNotifier.

## Proposta técnica
Documento 07 propõe migração para Riverpod para melhor suporte a testes, invalidação por autenticação e estados assíncronos tipados.

## Impacto da migração
- Reescrever todos os controllers para AsyncNotifier ou Notifier.
- Substituir todos os ChangeNotifierProvider por Provider/AsyncNotifierProvider do Riverpod.
- Estimativa: 2-3 semanas de trabalho.

## Decisão
Aguardando aprovação do proprietário antes de executar.
```

---

## Resumo de prioridades e ordem de execução

| # | Tarefa | Prioridade | Branch sugerida |
|---|---|---|---|
| 1 | Corrigir paleta de cores | ALTA | `fix/paleta-aprovada` |
| 2 | Centralizar configuração de ambiente | ALTA | `fix/paleta-aprovada` (mesmo PR) |
| 7 | Criar migrações SQL faltantes | ALTA | `feat/migrações-faltantes` |
| 8 | Criar funções transacionais | ALTA | `feat/funcoes-transacionais` |
| 9 | Atualizar API para usar funções | ALTA | `feat/funcoes-transacionais` (mesmo PR) |
| 3 | Centralizar tratamento de erros | MÉDIA | `refactor/core-errors` |
| 4 | Criar use cases de domínio | MÉDIA | `refactor/use-cases` |
| 6 | Criar testes unitários | MÉDIA | `feat/testes-unitarios` |
| 10 | Exportar contrato OpenAPI | MÉDIA | `docs/openapi` |
| 12 | Documentar ADRs | MÉDIA | `docs/adr` |
| 5 | Reorganizar por features | BAIXA | `refactor/estrutura-features` |
| 11 | Separar módulos NestJS | BAIXA | `refactor/api-modulos` |

---

## Regras inegociáveis para o agente executor

1. **Nunca editar migrações já aplicadas** (`20261127*` e `20261128*`). Criar sempre novos arquivos com timestamp mais recente.
2. **Nunca alterar comportamento de produto** sem aprovação do proprietário. Refatoração preserva comportamento.
3. **Nunca incluir credenciais** (`service_role`, senhas, tokens) em arquivos do repositório.
4. **Nunca fazer deploy em produção.** Toda mudança passa por desenvolvimento → homologação → aprovação.
5. **Nunca declarar uma tarefa concluída** se os testes associados não passarem.
6. **Uma branch por grupo de tarefas relacionadas.** Nunca misturar refatoração com novas funcionalidades no mesmo PR.
7. **A paleta aprovada é `#8FAD15`, `#001489`, `#F5F1E8`.** A paleta atual (`#2457C5`, `#F7F3E8`) deve ser substituída integralmente.
8. **O contrato entre camadas é o repositório.** Controllers não chamam datasources. Páginas não chamam repositórios diretamente.
9. **Dúvidas sobre regras de negócio bloqueiam a implementação.** Registrar como PENDENTE e aguardar definição do proprietário.
10. **Toda decisão arquitetural nova deve gerar um ADR** em `docs/decisions/`.
