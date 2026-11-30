import 'dart:math';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_dialog.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/copy_actions_dialog.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/transfer_dialog.dart';
import 'package:meu_acervo/features/contributions/presentation/pages/contribution_page.dart';
import 'package:meu_acervo/shared/greetings.dart';
import 'package:meu_acervo/shared/widgets/page_meter.dart';

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({super.key});

  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage> {
  final _query = TextEditingController();
  bool _showCatalog = false;
  late final Future<String> _greeting;
  static const _shortcuts = {
    '/paginometro': 'Paginômetro',
    '/mascote': 'Mascote',
    '/conta': 'Conta',
    '/emprestimos': 'Empréstimos',
  };
  final _preferences = SharedPreferencesAsync();
  String? _shortcut;
  int _meterRevision = 0;

  Future<void> _openAndRefreshMeter(String path) async {
    await context.push(path);
    if (mounted) setState(() => _meterRevision++);
  }

  String get _shortcutKey =>
      'shortcut_${context.read<SessionController>().session?.user.id}';

  Future<void> _loadShortcut() async {
    try {
      final route = await _preferences.getString(_shortcutKey);
      if (mounted && _shortcuts.containsKey(route)) {
        setState(() => _shortcut = route);
      }
    } catch (_) {
      // The shortcut remains optional on devices without local preferences.
    }
  }

  Future<void> _editShortcut() async {
    final route = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Atalho da barra'),
        children: [
          for (final item in _shortcuts.entries)
            SimpleDialogOption(
              onPressed: () => context.pop(item.key),
              child: Text(item.value),
            ),
          SimpleDialogOption(
            onPressed: () => context.pop(''),
            child: const Text('Remover atalho'),
          ),
        ],
      ),
    );
    if (!mounted || route == null) return;
    setState(() => _shortcut = route.isEmpty ? null : route);
    try {
      await _preferences.setString(_shortcutKey, route);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível salvar o atalho neste dispositivo.',
            ),
          ),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionController>().session;
    final name = session?.user.email
        ?.split('@')
        .first
        .split(RegExp(r'[._+-]'))
        .first;
    _greeting = _pickGreeting(session?.user.id, name);
    _loadShortcut();
  }

  Future<String> _pickGreeting(String? account, String? name) async {
    final preferences = SharedPreferencesAsync();
    final key = 'last_greeting_$account';
    final picker = const GreetingPicker();
    String phrase;
    try {
      final previous = await preferences.getString(key);
      phrase = picker.pick(
        DateTime.now(),
        previous: previous,
        random: Random(),
      );
      await preferences.setString(key, phrase);
    } catch (_) {
      phrase = picker.pick(DateTime.now(), previous: null, random: Random());
    }
    return phrase.replaceFirst(
      '{name}',
      name == null || name.isEmpty ? 'leitor' : name,
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _createAcervo() async {
    final library = context.read<LibraryController>();
    final id = const Uuid().v4();
    await showDialog<bool>(
      context: context,
      builder: (_) => _EditDialog(
        title: 'Novo acervo',
        label: 'Nome do acervo',
        maximumLength: 120,
        button: 'Criar acervo',
        validate: (value) => value.isEmpty ? 'Informe um nome.' : null,
        submit: (name) => library.createAcervo(id, name),
      ),
    );
  }

  Future<void> _addManual() async {
    final library = context.read<LibraryController>();
    final saved = await showDialog<Edition>(
      context: context,
      builder: (_) => const ManualEditionDialog(),
    );
    if (!mounted || saved == null) return;
    _query.text = saved.title;
    library.query = saved.title;
    library.searchCategory = null;
    await library.search();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Título privado salvo.')));
    if (library.selected != null) await _register(saved);
  }

  void _cover(Edition edition) {
    final api = context.read<AcervoApi>();
    showDialog<void>(
      context: context,
      builder: (_) => CoverDialog(edition: edition, api: api),
    );
  }

  Future<void> _correct(Edition edition) async {
    final sent = await showDialog<Edition>(
      context: context,
      builder: (_) => ManualEditionDialog(correction: edition),
    );
    if (mounted && sent != null) context.push('/solicitacoes');
  }

  Future<void> _requestPublication(Edition edition) async {
    final api = context.read<AcervoApi>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Enviar para o catálogo global'),
        content: Text(
          'Após aprovação, os metadados de ${edition.title} ficarão visíveis no catálogo. Seus exemplares continuam privados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Enviar para análise'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await api.request(
        'catalog/contributions/${edition.workId}/publication',
        body: const {},
      );
      if (mounted) context.push('/solicitacoes');
    } on LibraryFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _register(Edition edition) async {
    final library = context.read<LibraryController>();
    final acervo = library.selected;
    if (acervo == null) return;
    final id = const Uuid().v4();
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _EditDialog(
        title: 'Adicionar ao acervo',
        subtitle: '${edition.title} · ${edition.label} · ${acervo.name}',
        label: 'Quantidade',
        initialValue: '1',
        maximumLength: 4,
        keyboard: TextInputType.number,
        button: 'Adicionar exemplares',
        validate: (value) {
          final quantity = int.tryParse(value);
          return quantity == null || quantity < 1 || quantity > 1000
              ? 'Informe uma quantidade entre 1 e 1.000.'
              : null;
        },
        submit: (value) =>
            library.register(acervo, id, edition, int.parse(value)),
      ),
    );
    if (mounted && added == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Exemplares adicionados ao acervo.')),
      );
    }
  }

  Future<void> _transfer(Acervo acervo) async {
    final library = context.read<LibraryController>();
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) =>
          TransferDialog(api: context.read<AcervoApi>(), acervo: acervo),
    );
    if (mounted && changed == true) await library.loadCopies();
  }

  Future<void> _signOut() async {
    try {
      await context.read<SessionController>().signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível sair. Tente novamente.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryController>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu Acervo'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Configurações',
            onSelected: (value) async {
              if (value == 'exit') {
                await _signOut();
              } else if (value == 'account') {
                await context.push('/conta');
              } else if (value == 'shortcut') {
                await _editShortcut();
              } else if (value == 'premium-admin') {
                await context.push('/admin/premium');
              } else {
                final id = context.read<SessionController>().session?.user.id;
                if (id != null) {
                  await Clipboard.setData(ClipboardData(text: id));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Código copiado.')),
                    );
                  }
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Text(
                  context.read<SessionController>().account ?? 'Minha conta',
                ),
              ),
              const PopupMenuItem(
                value: 'code',
                child: Text('Copiar código de conta'),
              ),
              const PopupMenuItem(
                value: 'account',
                child: Text('Conta e privacidade'),
              ),
              const PopupMenuItem(
                value: 'shortcut',
                child: Text('Personalizar atalho'),
              ),
              if (context.read<SessionController>().isPremiumAdmin)
                const PopupMenuItem(
                  value: 'premium-admin',
                  child: Text('Administração Premium'),
                ),
              const PopupMenuItem(value: 'exit', child: Text('Sair da conta')),
            ],
          ),
          const SizedBox(width: 12),
        ],
      ),
      bottomNavigationBar: BottomAppBar(
        height: MediaQuery.sizeOf(context).width < 450 ? 112 : null,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PopupMenuButton<String>(
              tooltip: 'Menu',
              onSelected: (route) => context.push(route),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: '/emprestimos',
                  child: Text('Empréstimos'),
                ),
                PopupMenuItem(value: '/mascote', child: Text('Mascote')),
                PopupMenuItem(value: '/premium', child: Text('Premium')),
                PopupMenuItem(
                  value: '/solicitacoes',
                  child: Text('Solicitações do catálogo'),
                ),
              ],
              icon: const Icon(Icons.menu),
            ),
            TextButton.icon(
              onPressed: null,
              icon: const Icon(Icons.collections_bookmark),
              label: const Text('Acervo'),
            ),
            TextButton.icon(
              onPressed: () => _openAndRefreshMeter('/leitura'),
              icon: const Icon(Icons.menu_book),
              label: const Text('Leitura'),
            ),
            TextButton.icon(
              onPressed: () => context.push('/social'),
              icon: const Icon(Icons.groups_outlined),
              label: const Text('Social'),
            ),
            if (_shortcut case final route?)
              IconButton(
                tooltip: _shortcuts[route]!,
                onPressed: () => _openAndRefreshMeter(route),
                icon: Icon(switch (route) {
                  '/paginometro' => Icons.insights,
                  '/mascote' => Icons.pets,
                  '/emprestimos' => Icons.swap_horiz,
                  _ => Icons.person,
                }),
              ),
          ],
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 960;
            final acervo = _acervoPanel(library);
            final catalog = _catalogPanel(library);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: desktop ? 24 : 12,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      FutureBuilder<String>(
                        future: _greeting,
                        builder: (context, snapshot) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              snapshot.data ?? '',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ),
                      ),
                      PageMeterPreview(
                        key: ValueKey(_meterRevision),
                        api: context.read<AcervoApi>(),
                      ),
                      if (!desktop)
                        SegmentedButton<bool>(
                          selected: {_showCatalog},
                          segments: const [
                            ButtonSegment(value: false, label: Text('Acervo')),
                            ButtonSegment(value: true, label: Text('Catálogo')),
                          ],
                          onSelectionChanged: (values) =>
                              setState(() => _showCatalog = values.single),
                        ),
                      if (!desktop) const SizedBox(height: 12),
                      Expanded(
                        child: desktop
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: acervo),
                                  const SizedBox(width: 20),
                                  Expanded(child: catalog),
                                ],
                              )
                            : _showCatalog
                            ? catalog
                            : acervo,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _acervoPanel(LibraryController library) {
    return _Panel(
      title: 'Seu acervo',
      action: OutlinedButton(
        onPressed: _createAcervo,
        child: const Text('Novo acervo'),
      ),
      children: [
        if (library.selected case final acervo?)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _transfer(acervo),
              icon: const Icon(Icons.import_export),
              label: const Text('Importar e exportar'),
            ),
          ),
        if (library.acervos.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            key: ValueKey(library.selected?.id),
            initialValue: library.selected?.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Acervo'),
            items: [
              for (final item in library.acervos)
                DropdownMenuItem(
                  value: item.id,
                  child: Text(item.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) {
              if (id != null) {
                library.select(
                  library.acervos.firstWhere((item) => item.id == id),
                );
              }
            },
          ),
          const SizedBox(height: 12),
          _Categories(
            selected: library.collectionCategory,
            change: (category) {
              library.collectionCategory = category;
              library.loadCopies();
            },
          ),
        ],
        if (library.isLoadingAcervos && library.acervos.isEmpty)
          const LinearProgressIndicator()
        else if (library.acervoError case final message?)
          _Notice(message: message, retry: library.loadAcervos)
        else if (library.selected == null)
          const _Notice(
            message: 'Crie um acervo para começar a guardar seus exemplares.',
          )
        else ...[
          if (library.collection?.items.isEmpty ?? false)
            const _Notice(
              message: 'Nenhum exemplar nesta seleção. Adicione uma edição pelo catálogo.',
            ),
          for (final copy in library.collection?.items ?? const <Copy>[])
            _EditionTile(
              key: ValueKey(copy.id),
              edition: copy.edition,
              cover: () => _cover(copy.edition),
              details: 'Exemplar ${copy.ordinal} de ${copy.quantity}',
              open: () => showDialog<void>(
                context: context,
                builder: (_) =>
                    CopyActionsDialog(acervo: library.selected!, copy: copy),
              ),
            ),
          if (library.isLoadingCollection) const LinearProgressIndicator(),
          if (library.collectionError case final message?)
            _Notice(message: message, retry: library.loadCopies)
          else if (library.collection?.nextOffset != null &&
              !library.isLoadingCollection)
            TextButton(
              onPressed: () => library.loadCopies(append: true),
              child: const Text('Carregar mais exemplares'),
            ),
        ],
      ],
    );
  }

  Widget _catalogPanel(LibraryController library) {
    void search() {
      library.query = _query.text;
      library.search();
    }

    return _Panel(
      title: 'Catálogo',
      action: OutlinedButton(
        onPressed: _addManual,
        child: const Text('Cadastrar manualmente'),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _query,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Título, editora ou ISBN',
                  counterText: '',
                ),
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => search(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: search, child: const Text('Buscar')),
          ],
        ),
        const SizedBox(height: 12),
        _Categories(
          selected: library.searchCategory,
          change: (category) {
            library.searchCategory = category;
            search();
          },
        ),
        if (library.selected == null)
          const _Notice(message: 'Crie um acervo para adicionar exemplares.'),
        if (library.catalog?.items.isEmpty ?? false)
          const _Notice(
            message:
                'Nenhuma edição encontrada. Tente outro termo ou categoria.',
          ),
        for (final edition in library.catalog?.items ?? const <Edition>[])
          _EditionTile(
            key: ValueKey(edition.id),
            edition: edition,
            cover: () => _cover(edition),
            correction: edition.isPrivate ? null : () => _correct(edition),
            open: () => _openAndRefreshMeter(
              Uri(
                path: '/leitura',
                queryParameters: {
                  'obra': edition.workId,
                  'titulo': edition.title,
                },
              ).toString(),
            ),
            add: library.selected == null ? null : () => _register(edition),
            publication: edition.isPrivate
                ? () => _requestPublication(edition)
                : null,
          ),
        if (library.isLoadingCatalog) const LinearProgressIndicator(),
        if (library.catalogError case final message?)
          _Notice(message: message, retry: library.search)
        else if (library.catalog?.nextOffset != null &&
            !library.isLoadingCatalog)
          TextButton(
            onPressed: () => library.search(append: true),
            child: const Text('Carregar mais edições'),
          ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, this.action, required this.children});

  final String title;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            ?action,
          ],
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    ),
  );
}

class _Categories extends StatelessWidget {
  const _Categories({required this.selected, required this.change});

  final Category? selected;
  final ValueChanged<Category?> change;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        ChoiceChip(
          label: const Text('Todos'),
          selected: selected == null,
          onSelected: (_) => change(null),
        ),
        for (final category in Category.values)
          ChoiceChip(
            label: Text(category.plural),
            selected: selected == category,
            onSelected: (_) => change(category),
          ),
      ],
    ),
  );
}

class _EditionTile extends StatelessWidget {
  const _EditionTile({
    super.key,
    required this.edition,
    this.open,
    this.details,
    this.add,
    this.publication,
    this.cover,
    this.correction,
  });

  final Edition edition;
  final VoidCallback? open;
  final String? details;
  final VoidCallback? add;
  final VoidCallback? publication;
  final VoidCallback? cover;
  final VoidCallback? correction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final metadata = [
      edition.category.singular,
      if (edition.isPrivate) 'Privado',
      edition.label,
      ?edition.publisher,
      ?edition.isbn,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: ListTile(
          onTap: open,
          title: Text(edition.title),
          subtitle: Text(details == null ? metadata : '$metadata\n$details'),
          trailing:
              add == null &&
                  publication == null &&
                  cover == null &&
                  correction == null
              ? null
              : Wrap(
                  children: [
                    if (cover != null ||
                        correction != null ||
                        publication != null)
                      PopupMenuButton<VoidCallback>(
                        tooltip: 'Opções de ${edition.title}',
                        onSelected: (action) => action(),
                        itemBuilder: (_) => [
                          if (cover case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Capa privada'),
                            ),
                          if (correction case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Sugerir correção'),
                            ),
                          if (publication case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Solicitar publicação'),
                            ),
                        ],
                      ),
                    if (add != null)
                      IconButton(
                        tooltip: 'Adicionar ${edition.title}',
                        icon: const Icon(Icons.add),
                        onPressed: add,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message, this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          if (retry != null)
            TextButton(onPressed: retry, child: const Text('Tentar novamente')),
        ],
      ),
    ),
  );
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({
    required this.title,
    this.subtitle,
    required this.label,
    this.initialValue = '',
    this.maximumLength,
    this.keyboard,
    required this.button,
    required this.validate,
    required this.submit,
  });

  final String title;
  final String? subtitle;
  final String label;
  final String initialValue;
  final int? maximumLength;
  final TextInputType? keyboard;
  final String button;
  final String? Function(String) validate;
  final Future<void> Function(String) submit;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _input = TextEditingController(
    text: widget.initialValue,
  );
  bool _saving = false;
  String? _error;
  String? _attemptedValue;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final value = _input.text.trim();
    setState(() {
      _saving = true;
      _error = null;
      _attemptedValue = value;
    });
    try {
      await widget.submit(value);
      if (mounted) Navigator.of(context).pop(true);
    } on LibraryFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.subtitle case final text?) ...[
              Text(text),
              const SizedBox(height: 12),
            ],
            TextFormField(
              autofocus: true,
              enabled: _attemptedValue == null,
              controller: _input,
              maxLength: widget.maximumLength,
              keyboardType: widget.keyboard,
              decoration: InputDecoration(
                labelText: widget.label,
                counterText: '',
              ),
              validator: (value) => widget.validate((value ?? '').trim()),
              onFieldSubmitted: (_) => _save(),
            ),
            if (_error case final message?) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(message)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Salvando…' : widget.button),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }
}
