import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/core/network/acervo_api.dart';

String pageMeterDay() => DateTime.now().toIso8601String().substring(0, 10);

class PageMeter extends StatelessWidget {
  const PageMeter({
    super.key,
    required this.pages,
    this.onRegister,
    this.onGoal,
    this.isToday = true,
    this.showHistory = false,
  });

  final Map<String, dynamic> pages;
  final VoidCallback? onRegister;
  final VoidCallback? onGoal;
  final bool isToday;
  final bool showHistory;

  @override
  Widget build(BuildContext context) {
    final goal = pages['goal'] as num?;
    final today = pages['today'] as num;
    final total = (pages['automatic'] as num) + (pages['manual'] as num);
    final history = pages['history'] as List<dynamic>? ?? const [];
    final weeklyTotal = history.fold<num>(
      0,
      (sum, day) => sum + (day['pages'] as num),
    );
    final busiestDay = history.fold<num>(
      1,
      (max, day) => (day['pages'] as num) > max ? day['pages'] as num : max,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Paginômetro', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              '$today páginas ${isToday ? 'hoje' : 'no dia selecionado'}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              '$total páginas lidas no total · ${pages['catalogued']} catalogadas nas obras acompanhadas',
            ),
            Text(
              '${pages['automaticToday']} automáticas · ${pages['rereadToday']} de releitura · ${today - (pages['automaticToday'] as num)} manuais adicionadas',
            ),
            if (goal != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (today / goal).clamp(0, 1).toDouble(),
                semanticsLabel: 'Meta diária',
                semanticsValue: '$today de $goal páginas',
              ),
              Text('Meta diária de $goal páginas'),
            ],
            if (showHistory && history.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Últimos 7 dias',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text('$weeklyTotal páginas no período'),
              const SizedBox(height: 6),
              for (final day in history)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 90,
                        child: Text(
                          MaterialLocalizations.of(context).formatShortDate(
                            DateTime.parse(day['day'] as String),
                          ),
                        ),
                      ),
                      Expanded(
                        child: ExcludeSemantics(
                          child: LinearProgressIndicator(
                            value: (day['pages'] as num) / busiestDay,
                            minHeight: 5,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 92,
                        child: Text(
                          '${day['pages']} páginas',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (onRegister != null || onGoal != null)
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: onRegister,
                    child: const Text('Registrar páginas'),
                  ),
                  TextButton(
                    onPressed: onGoal,
                    child: const Text('Editar meta'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class PageMeterPreview extends StatefulWidget {
  const PageMeterPreview({super.key, required this.api});

  final AcervoApi api;
  @override
  State<PageMeterPreview> createState() => _PageMeterPreviewState();
}

class _PageMeterPreviewState extends State<PageMeterPreview> {
  late var _pages = _load();

  Future<Map<String, dynamic>> _load() async =>
      await widget.api.request('reading/pages', query: {'day': pageMeterDay()})
          as Map<String, dynamic>;

  Future<void> _open() async {
    await context.push('/paginometro');
    if (mounted) setState(() => _pages = _load());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _pages,
    builder: (context, snapshot) {
      if (snapshot.data case final pages?) {
        return ListTile(
          dense: true,
          leading: const Icon(Icons.insights),
          title: const Text('Paginômetro'),
          subtitle: Text('${pages['today']} páginas hoje'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _open,
        );
      }
      return TextButton.icon(
        onPressed: _open,
        icon: const Icon(Icons.insights),
        label: const Text('Abrir Paginômetro'),
      );
    },
  );
}
