import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/shared/widgets/acervo_navigation.dart';

void main() {
  testWidgets('mantém cinco destinos na ordem aprovada e inicia em Home', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, state, shell) =>
              AcervoNavigation(location: state.uri.path, child: shell),
          branches: [
            for (final route in [
              '/acervo',
              '/leitura',
              '/',
              '/perfil',
              '/configuracoes',
            ])
              StatefulShellBranch(
                routes: [
                  GoRoute(path: route, builder: (_, _) => Text('Rota $route')),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    NavigationBar bar() => tester.widget(find.byType(NavigationBar));
    expect(
      bar().destinations.cast<NavigationDestination>().map(
        (item) => item.label,
      ),
      ['Acervo', 'Leitura', 'Home', 'Perfil', 'Configurações'],
    );
    expect(bar().selectedIndex, 2);

    await tester.tap(find.text('Acervo'));
    await tester.pumpAndSettle();
    expect(find.text('Rota /acervo'), findsOneWidget);
    expect(bar().selectedIndex, 0);
  });
}
