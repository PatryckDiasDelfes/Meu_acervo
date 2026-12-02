import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class AcervoNavigation extends StatelessWidget {
  const AcervoNavigation({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final StatefulNavigationShell child;
  static const _destinations = [
    (path: '/acervo', label: 'Acervo', icon: LucideIcons.library),
    (path: '/leitura', label: 'Leitura', icon: LucideIcons.bookOpen),
    (path: '/', label: 'Home', icon: LucideIcons.house),
    (path: '/perfil', label: 'Perfil', icon: LucideIcons.userRound),
    (
      path: '/configuracoes',
      label: 'Configurações',
      icon: LucideIcons.settings,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final current = _destinations.indexWhere((item) => item.path == location);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: child,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: NavigationBar(
              animationDuration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 120),
              selectedIndex: current < 0 ? 2 : current,
              onDestinationSelected: (index) => child.goBranch(index),
              destinations: [
                for (final item in _destinations)
                  NavigationDestination(
                    label: item.label,
                    icon: item.path == '/'
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Icon(
                                item.icon,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          )
                        : Icon(item.icon),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
