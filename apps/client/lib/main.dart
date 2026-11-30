import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/acervo_api.dart';
import 'data/datasources/organization_remote_datasource.dart';
import 'data/datasources/reading_remote_datasource.dart';
import 'data/datasources/social_remote_datasource.dart';
import 'data/repositories/rest_organization_repository.dart';
import 'data/repositories/rest_reading_repository.dart';
import 'data/repositories/rest_social_repository.dart';
import 'data/rest_library_repository.dart';
import 'presentation/account_page.dart';
import 'presentation/contribution_page.dart';
import 'presentation/controllers/organization_controller.dart';
import 'presentation/controllers/reading_controller.dart';
import 'presentation/controllers/social_controller.dart';
import 'presentation/library_controller.dart';
import 'presentation/organization_pages.dart';
import 'presentation/premium_admin_page.dart';
import 'presentation/premium_page.dart';
import 'presentation/reading_page.dart';
import 'presentation/recovery_page.dart';
import 'presentation/session_controller.dart';
import 'presentation/sign_in_page.dart';
import 'presentation/social_page.dart';
import 'presentation/workspace_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  const api = String.fromEnvironment('API_BASE_URL');

  if (supabaseUrl.isEmpty || key.isEmpty || api.isEmpty) {
    runApp(const SetupRequiredApp());
    return;
  }

  await Supabase.initialize(url: supabaseUrl, publishableKey: key);
  runApp(MeuAcervoApp(auth: Supabase.instance.client.auth, apiUrl: api));
}

ThemeData _theme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2457C5),
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: colors,
    fontFamily: 'Space Grotesk',
    scaffoldBackgroundColor: brightness == Brightness.light
        ? const Color(0xFFF7F3E8)
        : colors.surface,
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

class MeuAcervoApp extends StatefulWidget {
  const MeuAcervoApp({super.key, required this.auth, required this.apiUrl});

  final GoTrueClient auth;
  final String apiUrl;

  @override
  State<MeuAcervoApp> createState() => _MeuAcervoAppState();
}

class _MeuAcervoAppState extends State<MeuAcervoApp> {
  late final _session = SessionController(widget.auth);
  final _http = http.Client();

  late final AcervoApi _api = AcervoApi(
    widget.apiUrl.replaceFirst(RegExp(r'/$'), ''),
    _http,
    () => _session.session?.accessToken,
  );

  // Repositórios construídos uma vez e reutilizados nas rotas
  late final _readingRepository =
      RestReadingRepository(ReadingRemoteDataSource(_api));
  late final _orgRepository =
      RestOrganizationRepository(OrganizationRemoteDataSource(_api));
  late final _socialRepository =
      RestSocialRepository(SocialRemoteDataSource(_api));

  late final _router = GoRouter(
    refreshListenable: _session,
    redirect: (_, state) {
      final authenticated = _session.session != null;
      final onSignIn = state.matchedLocation == '/entrar';
      final recovering = state.matchedLocation == '/recuperar-senha';
      if (authenticated && _session.recovering) {
        return recovering ? null : '/recuperar-senha';
      }
      if (recovering) return authenticated ? '/' : '/entrar';
      if (!authenticated && !onSignIn) return '/entrar';
      if (authenticated && onSignIn) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/admin/premium',
        redirect: (_, _) => _session.isPremiumAdmin ? null : '/',
        builder: (_, _) => PremiumAdminPage(api: _api),
      ),
      GoRoute(
        path: '/recuperar-senha',
        builder: (_, _) => const RecoveryPage(),
      ),
      GoRoute(path: '/conta', builder: (_, _) => const AccountPage()),

      // Paginômetro — só leitura de páginas do dia
      GoRoute(
        path: '/paginometro',
        builder: (_, _) => ChangeNotifierProvider(
          create: (_) {
            final c = ReadingController(_readingRepository);
            unawaited(c.initialize(meterOnly: true));
            return c;
          },
          child: const _ReadingPageWrapper(meterOnly: true),
        ),
      ),

      // Leitura completa
      GoRoute(
        path: '/leitura',
        builder: (_, state) {
          final work = state.uri.queryParameters['obra'];
          final title = state.uri.queryParameters['titulo'];
          return ChangeNotifierProvider(
            create: (_) {
              final c = ReadingController(_readingRepository);
              unawaited(c.initialize(initialWork: work, initialTitle: title));
              return c;
            },
            child: _ReadingPageWrapper(
              initialWork: work,
              initialTitle: title,
            ),
          );
        },
      ),

      // Empréstimos
      GoRoute(
        path: '/emprestimos',
        builder: (_, _) => ChangeNotifierProvider(
          create: (_) {
            final c = LoansController(_orgRepository);
            unawaited(c.load());
            return c;
          },
          child: const _LoansPageWrapper(),
        ),
      ),

      // Mascote
      GoRoute(
        path: '/mascote',
        builder: (_, _) => ChangeNotifierProvider(
          create: (_) {
            final c = MascotController(_orgRepository);
            unawaited(c.load());
            return c;
          },
          child: const _MascotPageWrapper(),
        ),
      ),

      GoRoute(
        path: '/solicitacoes',
        builder: (_, _) => ContributionsPage(api: _api),
      ),

      // Social
      GoRoute(
        path: '/social',
        builder: (_, _) => ChangeNotifierProvider(
          create: (_) {
            final c = SocialController(_socialRepository);
            unawaited(c.load());
            return c;
          },
          child: const _SocialPageWrapper(),
        ),
      ),

      GoRoute(
        path: '/premium',
        builder: (_, _) => PremiumPage(api: _api),
      ),

      // Acervo principal
      GoRoute(
        path: '/',
        builder: (_, _) => ChangeNotifierProvider(
          key: ValueKey(_session.session?.user.id),
          create: (_) {
            final controller =
                LibraryController(RestLibraryRepository(_api));
            unawaited(controller.initialize());
            return controller;
          },
          child: const WorkspacePage(),
        ),
      ),

      GoRoute(path: '/entrar', builder: (_, _) => const SignInPage()),
    ],
  );

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: _session,
    child: Provider.value(
      value: _api,
      child: MaterialApp.router(
        title: 'Meu Acervo',
        debugShowCheckedModeBanner: false,
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        themeMode: ThemeMode.system,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        routerConfig: _router,
      ),
    ),
  );

  @override
  void dispose() {
    _router.dispose();
    _session.dispose();
    _http.close();
    super.dispose();
  }
}

// ── Wrappers para rotas que usam Provider ─────────────────────────────────────
// Necessários porque as páginas ainda recebem AcervoApi diretamente
// como parâmetro de construção (compatibilidade com WorkspacePage e dialogs).
// Podem ser removidos futuramente quando todas as páginas leram do Provider.

class _ReadingPageWrapper extends StatelessWidget {
  const _ReadingPageWrapper({
    this.meterOnly = false,
    this.initialWork,
    this.initialTitle,
  });
  final bool meterOnly;
  final String? initialWork;
  final String? initialTitle;

  @override
  Widget build(BuildContext context) => Consumer<ReadingController>(
    builder: (context, controller, _) {
      final api = context.read<AcervoApi>();
      return ReadingPage(
        api: api,
        meterOnly: meterOnly,
        initialWork: initialWork,
        initialTitle: initialTitle,
      );
    },
  );
}

class _LoansPageWrapper extends StatelessWidget {
  const _LoansPageWrapper();

  @override
  Widget build(BuildContext context) =>
      LoansPage(api: context.read<AcervoApi>());
}

class _MascotPageWrapper extends StatelessWidget {
  const _MascotPageWrapper();

  @override
  Widget build(BuildContext context) =>
      MascotPage(api: context.read<AcervoApi>());
}

class _SocialPageWrapper extends StatelessWidget {
  const _SocialPageWrapper();

  @override
  Widget build(BuildContext context) =>
      SocialPage(api: context.read<AcervoApi>());
}

// ── SetupRequiredApp ──────────────────────────────────────────────────────────

class SetupRequiredApp extends StatelessWidget {
  const SetupRequiredApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Meu Acervo',
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    home: const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Meu Acervo precisa da configuração da API e do Supabase. '
            'Consulte o README para iniciar o ambiente.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
