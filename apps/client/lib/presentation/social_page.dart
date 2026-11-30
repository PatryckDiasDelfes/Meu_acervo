import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../data/acervo_api.dart';
import '../data/datasources/social_remote_datasource.dart';
import '../data/repositories/rest_social_repository.dart';
import '../domain/social.dart';
import 'controllers/social_controller.dart';
import 'session_controller.dart';

class SocialPage extends StatefulWidget {
  const SocialPage({super.key, required this.api});
  final AcervoApi api;

  @override
  State<SocialPage> createState() => _SocialPageState();
}

class _SocialPageState extends State<SocialPage> {
  late final SocialController _controller;

  @override
  void initState() {
    super.initState();
    _controller = SocialController(
      RestSocialRepository(SocialRemoteDataSource(widget.api)),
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

  Future<void> _dialog(
    String title, {
    SocialPost? post,
    bool preferences = false,
  }) async {
    final input = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _SocialForm(
        title: title,
        settings: preferences ? _controller.preferences : null,
        report: post != null,
      ),
    );
    if (input == null || !mounted) return;
    if (preferences) {
      await _controller.updatePreferences(
        input['displayName'] as String,
        input['automatic'] as bool,
      );
    } else if (post != null) {
      await _controller.reportPost(post.id, input['reason'] as String);
    } else {
      await _controller.createPost(
        const Uuid().v4(),
        input['caption'] as String,
        input['visibility'] as String,
      );
    }
  }

  Future<void> _block(String id, bool active) async {
    if (active) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Bloquear esta conta?'),
          content: const Text(
            'Vocês deixarão de ver as atividades um do outro no feed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Bloquear'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    await _controller.toggleBlock(id, active);
  }

  Future<void> _openComments(SocialPost post) async {
    final repo =
        RestSocialRepository(SocialRemoteDataSource(widget.api));
    await showDialog<void>(
      context: context,
      builder: (_) => _CommentsDialog(repository: repo, postId: post.id),
    );
    if (mounted) _controller.load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final metadata =
        context.read<SessionController>().session?.user.appMetadata;
    final isModerator =
        metadata?['meu_acervo_social_moderator'] == true;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Social'),
        actions: [
          IconButton(
            tooltip: 'Atualizar feed',
            onPressed: c.busy ? null : () => _controller.load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (isModerator)
                SegmentedButton<bool>(
                  selected: {c.review},
                  segments: const [
                    ButtonSegment(value: false, label: Text('Feed')),
                    ButtonSegment(value: true, label: Text('Denúncias')),
                  ],
                  onSelectionChanged: c.busy
                      ? null
                      : (values) => _controller.switchView(values.single),
                ),
              if (c.busy) const LinearProgressIndicator(),
              if (c.message case final message?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Semantics(liveRegion: true, child: Text(message)),
                ),
              if (c.review) ...[
                if (!c.busy && c.reports.isEmpty)
                  const ListTile(title: Text('Nenhuma denúncia pendente.')),
                for (final report in c.reports)
                  Card(
                    child: ListTile(
                      title: Text(report.caption),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(report.reason),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: c.busy
                                    ? null
                                    : () => _controller.decideReport(
                                        report, 'dismissed'),
                                child: const Text('Arquivar denúncia'),
                              ),
                              FilledButton(
                                onPressed: c.busy
                                    ? null
                                    : () => _controller.decideReport(
                                        report, 'hidden'),
                                child: const Text('Ocultar atividade'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ] else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: c.busy
                          ? null
                          : () => _dialog('Criar publicação'),
                      child: const Text('Nova publicação'),
                    ),
                    OutlinedButton(
                      onPressed: c.busy || c.preferences == null
                          ? null
                          : () => _dialog(
                              'Preferências do Social',
                              preferences: true,
                            ),
                      child: const Text('Preferências'),
                    ),
                  ],
                ),
                SwitchListTile(
                  title: const Text('Somente contas que sigo'),
                  value: c.followingOnly,
                  onChanged: c.busy
                      ? null
                      : (v) => _controller.setFollowingOnly(v),
                ),
                if (c.following.isNotEmpty)
                  ExpansionTile(
                    title: const Text('Contas que sigo'),
                    children: [
                      for (final account in c.following)
                        ListTile(
                          title: Text(
                            account.name ??
                                'Conta ${account.id.substring(0, 8)}',
                          ),
                          trailing: TextButton(
                            onPressed: c.busy
                                ? null
                                : () => _controller.unfollow(account.id),
                            child: const Text('Deixar de seguir'),
                          ),
                        ),
                    ],
                  ),
                if (c.blocks.isNotEmpty)
                  ExpansionTile(
                    title: const Text('Contas bloqueadas'),
                    children: [
                      for (final id in c.blocks)
                        ListTile(
                          title: Text('Conta ${id.substring(0, 8)}'),
                          trailing: TextButton(
                            onPressed: c.busy
                                ? null
                                : () => _block(id, false),
                            child: const Text('Desbloquear'),
                          ),
                        ),
                    ],
                  ),
                if (!c.busy && c.message == null && c.feed.isEmpty)
                  const ListTile(
                    title: Text('Nenhuma atividade no feed.'),
                  ),
                for (final post in c.feed) _activity(post),
                if (c.nextOffset != null)
                  TextButton(
                    onPressed: c.busy
                        ? null
                        : () => _controller.load(append: true),
                    child: const Text('Carregar mais atividades'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _activity(SocialPost post) {
    final c = _controller;
    final private = post.visibility == 'private';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${post.author} · ${post.kind == 'reading' ? 'Leitura' : 'Publicação'} · ${private ? 'Privada' : 'Comunidade'}',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(post.caption),
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: c.busy ? null : () => _controller.toggleLike(post),
                  icon: Icon(
                    post.liked ? Icons.favorite : Icons.favorite_border,
                  ),
                  label: Text(
                    '${post.liked ? 'Descurtir' : 'Curtir'} · ${post.likeCount}',
                  ),
                ),
                TextButton(
                  onPressed: c.busy ? null : () => _openComments(post),
                  child: Text('Comentários · ${post.commentCount}'),
                ),
                if (!post.own)
                  TextButton(
                    onPressed: c.busy
                        ? null
                        : () => _controller.toggleFollow(post),
                    child: Text(
                      post.following ? 'Deixar de seguir' : 'Seguir',
                    ),
                  ),
                if (post.own)
                  TextButton(
                    onPressed: c.busy
                        ? null
                        : () => _controller.toggleVisibility(post),
                    child: Text(
                      private ? 'Publicar na comunidade' : 'Tornar privada',
                    ),
                  ),
                if (!post.own) ...[
                  TextButton(
                    onPressed: c.busy
                        ? null
                        : () => _dialog('Denunciar atividade', post: post),
                    child: const Text('Denunciar'),
                  ),
                  TextButton(
                    onPressed: c.busy
                        ? null
                        : () => _block(post.authorId, true),
                    child: const Text('Bloquear'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── _SocialForm ───────────────────────────────────────────────────────────────

class _SocialForm extends StatefulWidget {
  const _SocialForm({
    required this.title,
    required this.settings,
    required this.report,
  });

  final String title;
  final SocialPreferences? settings;
  final bool report;

  @override
  State<_SocialForm> createState() => _SocialFormState();
}

class _SocialFormState extends State<_SocialForm> {
  final _form = GlobalKey<FormState>();
  late final _input = TextEditingController(
    text: widget.settings?.displayName,
  );
  late bool _flag = widget.settings?.automatic ?? false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preferences = widget.settings != null;
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _input,
                autofocus: true,
                maxLength: preferences
                    ? 60
                    : widget.report
                    ? 500
                    : 1800,
                maxLines: preferences ? 1 : 4,
                decoration: InputDecoration(
                  labelText: preferences
                      ? 'Nome de exibição'
                      : widget.report
                      ? 'Motivo'
                      : 'Sua mensagem',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Preencha este campo.' : null,
              ),
              if (!widget.report)
                SwitchListTile(
                  value: _flag,
                  title: Text(
                    preferences
                        ? 'Criar atividades automáticas privadas'
                        : 'Visível para a comunidade',
                  ),
                  subtitle: preferences
                      ? const Text(
                          'Você escolhe se publica cada atividade.',
                        )
                      : null,
                  onChanged: (v) => setState(() => _flag = v),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            final text = _input.text.trim();
            Navigator.pop(
              context,
              preferences
                  ? {'displayName': text, 'automatic': _flag}
                  : widget.report
                  ? {'reason': text}
                  : {
                      'caption': text,
                      'visibility': _flag ? 'community' : 'private',
                    },
            );
          },
          child: Text(widget.report ? 'Enviar denúncia' : 'Salvar'),
        ),
      ],
    );
  }
}

// ── _CommentsDialog ───────────────────────────────────────────────────────────

class _CommentsDialog extends StatefulWidget {
  const _CommentsDialog({
    required this.repository,
    required this.postId,
  });
  final SocialRepository repository;
  final String postId;

  @override
  State<_CommentsDialog> createState() => _CommentsDialogState();
}

class _CommentsDialogState extends State<_CommentsDialog> {
  final _input = TextEditingController();
  String? _pendingId;
  String? _pendingText;
  late final CommentsController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CommentsController(widget.repository, widget.postId);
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
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final message = _input.text.trim();
    if (message.isEmpty) {
      setState(() => _controller.error = 'Escreva o comentário antes de enviar.');
      return;
    }
    if (message != _pendingText) {
      _pendingText = message;
      _pendingId = const Uuid().v4();
    }
    _controller.addComment(_pendingId!, message).then((_) {
      _pendingText = null;
      _pendingId = null;
      if (mounted) _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return PopScope(
      canPop: !c.busy,
      child: AlertDialog(
        title: const Text('Comentários'),
        scrollable: true,
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _input,
                maxLength: 1000,
                maxLines: 3,
                enabled: !c.busy,
                decoration:
                    const InputDecoration(labelText: 'Seu comentário'),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: c.busy ? null : _send,
                  child: const Text('Comentar'),
                ),
              ),
              if (c.busy) const LinearProgressIndicator(),
              if (c.error case final error?)
                Semantics(liveRegion: true, child: Text(error)),
              if (!c.busy && c.comments.isEmpty && c.error == null)
                const Text('Nenhum comentário.'),
              for (final item in c.comments)
                ListTile(
                  title: Text(item.author),
                  subtitle: Text(item.message),
                  trailing: item.own
                      ? IconButton(
                          tooltip: 'Remover meu comentário',
                          onPressed: c.busy
                              ? null
                              : () => _controller.removeComment(item.id),
                          icon: const Icon(Icons.delete_outline),
                        )
                      : null,
                ),
              if (c.nextOffset != null)
                TextButton(
                  onPressed: c.busy
                      ? null
                      : () => _controller.load(append: true),
                  child: const Text('Carregar mais comentários'),
                ),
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
