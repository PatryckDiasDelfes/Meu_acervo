import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../data/acervo_api.dart';
import '../data/datasources/organization_remote_datasource.dart';
import '../data/repositories/rest_organization_repository.dart';
import '../domain/library.dart';
import '../domain/organization.dart';
import 'controllers/organization_controller.dart';
import 'session_controller.dart';

String _loanDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

// ── CopyActionsDialog ─────────────────────────────────────────────────────────

class CopyActionsDialog extends StatefulWidget {
  const CopyActionsDialog({
    super.key,
    required this.api,
    required this.acervo,
    required this.copy,
  });

  final AcervoApi api;
  final Acervo acervo;
  final Copy copy;

  @override
  State<CopyActionsDialog> createState() => _CopyActionsDialogState();
}

class _CopyActionsDialogState extends State<CopyActionsDialog> {
  final _shelfName = TextEditingController();
  final _borrower = TextEditingController();
  final _loanId = const Uuid().v4();
  String? _lastShelfName;
  String? _newShelfId;
  DateTime? _dueDate;

  late final CopyActionsController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CopyActionsController(
      RestOrganizationRepository(
        OrganizationRemoteDataSource(widget.api),
      ),
      widget.acervo.id,
      widget.copy.id,
    );
    _controller.addListener(_onUpdate);
    _controller.load();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    _controller.dispose();
    _shelfName.dispose();
    _borrower.dispose();
    super.dispose();
  }

  void _createShelf() {
    final name = _shelfName.text.trim();
    if (name.isEmpty) {
      setState(() => _controller.message = 'Informe o nome da estante.');
      return;
    }
    if (_lastShelfName != name) {
      _lastShelfName = name;
      _newShelfId = const Uuid().v4();
    }
    _controller.createShelf(_newShelfId!, name).then((_) {
      if (mounted) _shelfName.clear();
    });
  }

  Future<void> _confirmAndMove() async {
    final dest = _controller.selectedShelfId;
    if (dest == null) return;
    final currentShelf = _controller.location?.shelf;
    final destShelf = _controller.shelves
        .where((s) => s.id == dest)
        .firstOrNull;
    if (destShelf == null) return;

    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Confirmar mudança de estante'),
        content: Text(
          'Mover este exemplar de ${currentShelf?.name ?? 'Sem estante'} para ${destShelf.name}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return;
    await _controller.moveCopy();
  }

  Future<void> _pickDueDate() async {
    final today = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 20, today.month, today.day),
      helpText: 'Escolher vencimento',
      cancelText: 'Cancelar',
      confirmText: 'Definir prazo',
    );
    if (mounted && value != null) setState(() => _dueDate = value);
  }

  void _lend() {
    final recipient = _borrower.text.trim();
    if (!RegExp(r'^[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$')
        .hasMatch(recipient)) {
      setState(
        () => _controller.message = 'Informe um código de conta válido.',
      );
      return;
    }
    _controller.createLoan(_loanId, recipient, _dueDate);
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final location = c.location;
    final shelf = location?.shelf;
    final loaned = location?.loaned ?? false;

    return PopScope(
      canPop: !c.busy,
      child: AlertDialog(
        title: Text(widget.copy.edition.title),
        scrollable: true,
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.copy.edition.label} · Exemplar ${widget.copy.ordinal} de ${widget.copy.quantity}',
              ),
              if (c.busy) const LinearProgressIndicator(),
              if (c.message case final message?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Semantics(liveRegion: true, child: Text(message)),
                ),
              if (location == null)
                TextButton(
                  onPressed: c.busy ? null : _controller.load,
                  child: const Text('Atualizar'),
                )
              else ...[
                const SizedBox(height: 16),
                Text('Estante atual: ${shelf?.name ?? 'Sem estante'}'),
                const SizedBox(height: 12),
                if (loaned) ...[
                  const Text('Exemplar indisponível durante o empréstimo.'),
                  OutlinedButton(
                    onPressed: c.busy
                        ? null
                        : () {
                            Navigator.pop(context);
                            context.push('/emprestimos');
                          },
                    child: const Text('Ver empréstimos'),
                  ),
                ] else ...[
                  if (c.shelves.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      key: ValueKey(c.selectedShelfId),
                      initialValue: c.selectedShelfId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Estante de destino',
                      ),
                      items: [
                        for (final s in c.shelves)
                          DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              s.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: c.busy
                          ? null
                          : (v) => _controller.selectShelf(v),
                    ),
                    TextButton(
                      onPressed: c.busy ||
                              c.selectedShelfId == null ||
                              c.selectedShelfId == shelf?.id
                          ? null
                          : _confirmAndMove,
                      child: const Text('Mover exemplar'),
                    ),
                  ],
                  TextField(
                    controller: _shelfName,
                    maxLength: 120,
                    enabled: !c.busy,
                    decoration: const InputDecoration(
                      labelText: 'Nome da nova estante',
                      counterText: '',
                    ),
                  ),
                  TextButton(
                    onPressed: c.busy ? null : _createShelf,
                    child: const Text('Criar estante'),
                  ),
                  const Divider(),
                  TextField(
                    controller: _borrower,
                    enabled: !c.busy,
                    decoration: const InputDecoration(
                      labelText: 'Código da conta destinatária',
                      helperText:
                          'O destinatário pode copiar o código em Configurações.',
                      helperMaxLines: 2,
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: c.busy ? null : _pickDueDate,
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          _dueDate == null
                              ? 'Definir prazo (opcional)'
                              : 'Vence em ${_loanDate(_dueDate!)}',
                        ),
                      ),
                      if (_dueDate != null)
                        IconButton(
                          onPressed: c.busy
                              ? null
                              : () => setState(() => _dueDate = null),
                          tooltip: 'Remover prazo',
                          icon: const Icon(Icons.clear),
                        ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: c.busy ? null : _lend,
                    child: const Text('Registrar empréstimo'),
                  ),
                ],
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: c.busy ? null : () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
}

// ── LoansPage ─────────────────────────────────────────────────────────────────

class LoansPage extends StatefulWidget {
  const LoansPage({super.key, required this.api});
  final AcervoApi api;

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  late final LoansController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LoansController(
      RestOrganizationRepository(OrganizationRemoteDataSource(widget.api)),
    );
    _controller.addListener(_onUpdate);
    _controller.load();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _act(String id, String action) async {
    if (action == 'request_cancellation' || action == 'confirm_cancellation') {
      final request = action == 'request_cancellation';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(
            request ? 'Solicitar cancelamento?' : 'Confirmar cancelamento?',
          ),
          content: Text(
            request
                ? 'O exemplar fica reservado até o destinatário confirmar.'
                : 'A confirmação encerra o empréstimo e libera o exemplar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Voltar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    await _controller.updateState(id, action);
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final code =
        context.read<SessionController>().session?.user.id;
    final pending =
        c.notifications.where((n) => !n.read).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Empréstimos'),
        actions: [
          IconButton(
            tooltip: 'Atualizar empréstimos',
            onPressed: c.busy ? null : _controller.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (code != null)
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Código copiado.')),
                      );
                    }
                  },
                  child: const Text('Copiar meu código de conta'),
                ),
              if (c.busy) const LinearProgressIndicator(),
              if (c.error case final error?) Text(error),
              if (pending.isNotEmpty) ...[
                Text(
                  'Notificações',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final n in pending)
                  ListTile(
                    title: Text(n.title),
                    subtitle: Text(switch (n.kind) {
                      'pending_receipt' =>
                        'Há um empréstimo aguardando seu recebimento.',
                      'borrowed' => 'O destinatário confirmou o recebimento.',
                      'return_requested' =>
                        'O destinatário solicitou a devolução.',
                      'returned' => 'O proprietário confirmou a devolução.',
                      'cancel_requested' =>
                        'O proprietário solicitou o cancelamento.',
                      'cancelled' =>
                        'O destinatário confirmou o cancelamento.',
                      'overdue' => 'O prazo do empréstimo venceu.',
                      _ => 'O empréstimo foi atualizado.',
                    }),
                    trailing: IconButton(
                      onPressed: c.busy
                          ? null
                          : () => _controller.markNotificationRead(n.id),
                      tooltip: 'Marcar notificação como lida',
                      icon: const Icon(Icons.done),
                    ),
                  ),
              ],
              if (c.loans.isEmpty && !c.busy)
                const ListTile(
                  title: Text('Nenhum empréstimo registrado.'),
                ),
              for (final loan in c.loans) _loanCard(loan),
            ],
          ),
        ),
      ),
    );
  }

  Widget _loanCard(Loan loan) {
    final title = switch (loan.state) {
      'pending_receipt' => 'Aguardando recebimento',
      'borrowed' => 'Emprestado',
      'return_requested' => 'Devolução solicitada',
      'cancel_requested' => 'Aguardando confirmação do cancelamento',
      'cancelled' => 'Cancelado',
      'returned' => 'Devolvido',
      _ => 'Estado indisponível',
    };
    final (action, label) = switch ((loan.state, loan.isLender)) {
      ('pending_receipt', false) => ('received', 'Confirmar recebimento'),
      ('borrowed', false) => ('request_return', 'Solicitar devolução'),
      ('return_requested', true) => ('confirm_return', 'Confirmar devolução'),
      ('pending_receipt', true) => (
        'request_cancellation',
        'Solicitar cancelamento',
      ),
      ('cancel_requested', false) => (
        'confirm_cancellation',
        'Confirmar cancelamento',
      ),
      _ => (null, null),
    };
    return Card(
      child: ListTile(
        title: Text(loan.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${loan.edition} · ${loan.isLender ? 'Enviado' : 'Recebido'}',
            ),
            Text(title),
            if (loan.dueAt != null)
              Text('Vencimento em ${_loanDate(loan.dueAt!)}'),
            if (action != null)
              FilledButton(
                onPressed: _controller.busy
                    ? null
                    : () => _act(loan.id, action),
                child: Text(label!),
              ),
          ],
        ),
      ),
    );
  }
}

// ── MascotPage ────────────────────────────────────────────────────────────────

class MascotPage extends StatefulWidget {
  const MascotPage({super.key, required this.api});
  final AcervoApi api;

  @override
  State<MascotPage> createState() => _MascotPageState();
}

class _MascotPageState extends State<MascotPage> {
  late final MascotController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MascotController(
      RestOrganizationRepository(OrganizationRemoteDataSource(widget.api)),
    );
    _controller.addListener(_onUpdate);
    _controller.load();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    _controller.dispose();
    super.dispose();
  }

  IconData _rewardIcon(String id) => switch (id) {
    'bronze_paw' => Icons.pets,
    'blue_scarf' => Icons.checkroom,
    'golden_crown' => Icons.workspace_premium,
    _ => Icons.auto_awesome,
  };

  Color _rewardColor(String? id) => switch (id) {
    'bronze_paw' => const Color(0xff955d30),
    'blue_scarf' => const Color(0xff275cc6),
    'golden_crown' => const Color(0xffb58113),
    _ => Theme.of(context).colorScheme.primary,
  };

  Widget _avatar(String? equipped, String? stage) {
    final accent = _rewardColor(equipped ?? stage);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 152,
      height: 152,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          accent.withValues(alpha: 0.19),
          Theme.of(context).colorScheme.surface,
        ),
        shape: BoxShape.circle,
        border: Border.all(color: accent, width: stage == null ? 2 : 4),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const ExcludeSemantics(
            child: Text('🐈', style: TextStyle(fontSize: 78)),
          ),
          if (equipped == 'golden_crown')
            const Positioned(
              top: 3,
              child: ExcludeSemantics(
                child: Text('👑', style: TextStyle(fontSize: 33)),
              ),
            ),
          if (equipped == 'blue_scarf')
            Positioned(
              bottom: 41,
              right: 32,
              child: Transform.rotate(
                angle: -.18,
                child: Container(
                  width: 36,
                  height: 8,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          if (equipped == 'bronze_paw')
            Positioned(
              bottom: 9,
              right: 16,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: accent,
                child:
                    const Icon(Icons.pets, color: Colors.white, size: 17),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Mascote')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Builder(builder: (_) {
            if (c.busy && c.mascot == null) {
              return const CircularProgressIndicator();
            }
            if (c.error != null && c.mascot == null) {
              return OutlinedButton(
                onPressed: _controller.load,
                child: const Text('Tentar carregar o mascote novamente'),
              );
            }
            final mascot = c.mascot!;
            final earned = mascot.xp % mascot.xpPerLevel;
            final unlocked = mascot.rewards
                .where((r) => r.unlocked)
                .toList()
              ..sort((a, b) => a.level.compareTo(b.level));
            final stage =
                unlocked.isEmpty ? null : unlocked.last.id;

            return SingleChildScrollView(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _avatar(mascot.equippedReward, stage),
                      Text(
                        mascot.name,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      Text('${mascot.breed} · ${mascot.coat}'),
                      Text('Nível ${mascot.level} · ${mascot.xp} XP'),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: earned / mascot.xpPerLevel,
                        semanticsLabel: 'Progresso até o próximo nível',
                        semanticsValue:
                            '$earned de ${mascot.xpPerLevel} XP',
                      ),
                      Text(
                        '${mascot.xpPerLevel - earned} XP para o próximo nível',
                      ),
                      const SizedBox(height: 12),
                      Text(
                        mascot.personality,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Recompensas',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      for (final reward in mascot.rewards)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            _rewardIcon(reward.id),
                            color: reward.unlocked
                                ? _rewardColor(reward.id)
                                : Theme.of(context).disabledColor,
                          ),
                          title: Text(reward.name),
                          subtitle: Text(
                            mascot.equippedReward == reward.id
                                ? 'Equipada'
                                : reward.unlocked
                                ? 'Desbloqueada'
                                : 'Desbloqueia no nível ${reward.level}',
                          ),
                          trailing: reward.unlocked
                              ? TextButton(
                                  onPressed: () => _controller.equipReward(
                                    mascot.equippedReward == reward.id
                                        ? null
                                        : reward.id,
                                  ),
                                  child: Text(
                                    mascot.equippedReward == reward.id
                                        ? 'Retirar'
                                        : 'Equipar',
                                  ),
                                )
                              : const Icon(
                                  Icons.lock_outline,
                                  semanticLabel: 'Bloqueada',
                                ),
                        ),
                      TextButton(
                        onPressed: () => context.go('/'),
                        child: const Text('Voltar ao acervo'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
