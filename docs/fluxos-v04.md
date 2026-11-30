# Fluxos do Meu Acervo v0.4

| Área | Comportamento |
|---|---|
| Cadastro manual | Livros, mangás e quadrinhos podem ser cadastrados com título e identificação da edição. Editora e ISBN ficam opcionais nesta versão. O título fica pesquisável somente pela conta que o criou e pode entrar no próprio acervo. |
| Moderação do catálogo | O proprietário do cadastro solicita publicação separadamente. Um moderador revisa os metadados e decide se o título entra no catálogo global. A decisão fica gravada. Exemplares e acervos preservam a privacidade original. |
| Social | Há publicações manuais e atividades automáticas de leitura. A conta ativa a criação automática nas preferências. Cada atividade nasce privada por padrão e pode ser publicada para contas autenticadas. |
| Bloqueios | O bloqueio é recíproco para a visibilidade no feed. Desbloquear restaura a visibilidade conforme as permissões de cada atividade. Empréstimos existentes seguem seus próprios estados. |
| Denúncias | Uma conta denuncia uma atividade visível de outro autor. Moderadores podem arquivar a denúncia ou ocultar a atividade comunitária. |
| Intervalos Premium | O servidor exige a permissão Premium para escolher início e fim e marcar ou desmarcar o intervalo. A seleção gratuita continua explícita por capítulo. |

As permissões de moderação e intervalo usam metadados de aplicação
assinados pelo Supabase. As contas comuns não podem se atribuir
essas permissões e o banco aplica RLS aos registros privados. Consulte
o [guia da API e do banco](../READ.ME.Banco) para provisionar
o login dedicado da API e configurar contas de moderação.

A visibilidade inicial privada, o alcance do bloqueio no feed e a
ativação manual de Premium são as convenções desta entrega. Capas
enviadas pelo usuário, fluxo de correção de registros globais,
seguidores e interações adicionais do Social, cobrança, XP e
evolução de mascotes continuam pendentes.
