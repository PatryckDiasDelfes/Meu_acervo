# Fluxos do Meu Acervo v0.3

| Área | Comportamento verificável |
|---|---|
| Leitura | Capítulos são acompanhados por obra e conta, mesmo sem exemplar. A seleção manual altera somente os capítulos selecionados. Cada volume reflete os capítulos explicitamente associados à sua edição. |
| Paginômetro | Mostra páginas catalogadas nas obras com progresso, páginas lidas e páginas do dia. Capítulos sem paginação não geram páginas. A meta é opcional. |
| Estantes | O usuário cria estantes no acervo e confirma uma mudança por exemplar. O exemplar preserva o UUID, e movimentos desatualizados são recusados. |
| Empréstimos | O destinatário confirma recebimento e solicita devolução. O proprietário confirma o retorno. As duas partes têm histórico e recebem notificações no app. |
| Mascote | Cinco gatos com atributos próprios. A primeira atribuição escolhe um mascote elegível e grava a associação. Desativar a elegibilidade afeta somente as novas atribuições. |
| Portabilidade | CSV e JSON são gerados por acervo. O JSON tem versão 1 e usa identificadores de edição do catálogo. A importação apresenta prévia e mescla exemplares sem alterar os existentes. |

## Convenções desta versão

- O Paginômetro fica na tela Leitura, fora dos controles de capítulos. A data
  usa o calendário local do usuário. O registro manual é um total **adicional**
  por dia para páginas que a marcação automática não contabilizou.
  Desmarcar um capítulo corrige sua contribuição para a contagem.
  Releituras e deduplicação por intervalos continuam abertas.
- O contrato inicial de capítulo usa rótulo e ordem editorial. Ele preserva
  lacunas sem impor a forma de ordenar extras, especiais ou capítulos sem número.
- Estantes são locais nomeados por acervo e a ação da versão funciona para um
  exemplar por vez. A interface usa um diálogo de confirmação. A versão
  bloqueia mudança de estante durante empréstimo aberto como comportamento
  provisório até a decisão do proprietário.
- O código de conta permite endereçar um empréstimo sem publicar dados
  pessoais. As notificações são internas ao app. Prazos, renovação,
  cancelamento, alertas externos e empréstimos sem conta seguem pendentes.
- A mesclagem falha integralmente se o arquivo contém um conflito, uma edição
  inexistente ou identificadores de origem repetidos. A mesma importação para
  o mesmo acervo pode ser repetida sem duplicatas. O formato v1 transporta
  a relação entre exemplares e edições. Estado de estantes, empréstimos e
  leitura fica fora desse contrato inicial.
- A biblioteca de componentes e a navegação foram usadas como implementação
  inicial do fluxo. A matriz final de ícones, telas e interações segue em aberto.

## Validação

O teste de integração roda com duas contas e verifica leitura sem posse,
capítulos 2 e 80, total conhecido e manual, volume, isolamento de estantes,
empréstimo até a devolução, privacidade das notificações, mascote persistente
e exportação/mesclagem idempotente.

As regras de publicação do cadastro manual, a matriz de privacidade e
moderação do Social, os benefícios pagos e os critérios de XP/evolução
continuam como decisões de produto na Especificação Mestra.
