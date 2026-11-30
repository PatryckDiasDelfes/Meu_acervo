# MEU ACERVO — ESPECIFICAÇÃO MESTRA DE PRODUTO, ARQUITETURA, UI E UX

**Versão:** 0.1 — consolidação inicial\
**Data:** 27/11/2026\
**Status:** documento-base de planejamento; não é autorização para iniciar a produção\
**Finalidade:** concentrar decisões, requisitos, padrões técnicos, regras de experiência, pendências e critérios que servirão de base para PRD detalhado, engenharia de prompt, tarefas de agentes e implementação.

> **Regra de leitura:** este documento diferencia decisões confirmadas de propostas e lacunas. Nenhum agente deve transformar uma proposta em requisito aprovado. Quando um detalhe não estiver recuperado, deve permanecer explicitamente pendente.

---

# 1. Visão e identidade do produto

O **Meu Acervo** é uma plataforma para catalogar, organizar, acompanhar e compartilhar coleções pessoais, inicialmente focada em **livros, mangás e quadrinhos**. A experiência combina acervo físico/digital, catálogo global, progresso de leitura, organização de exemplares, empréstimos, comunidade e gamificação.

O produto deve funcionar como uma aplicação coerente em dispositivos móveis e na Web, com a mesma conta, dados, permissões e regras de negócio. A interface Web deve ser realmente responsiva e adequada a desktop; não deve ser apenas uma tela mobile esticada.

## 1.1 Princípios do produto

- O catálogo global é separado do acervo particular de cada usuário.
- Obra, edição e exemplar são conceitos distintos.
- Ler uma obra não exige possuir um exemplar.
- O progresso de leitura deve aceitar leitura não linear e preservar lacunas.
- O usuário deve conseguir cadastrar manualmente algo que não encontrou no catálogo.
- A experiência deve ser visualmente rica, com personalidade geek, sem prejudicar legibilidade e eficiência.
- A arquitetura deve permitir expansão sem exigir reescrita dos módulos existentes.
- Recursos pagos não podem corromper ou restringir o acesso aos dados criados pelo usuário.

## 1.2 O que o produto é

- Aplicação multiplataforma Flutter: Android, iOS e Web.
- Plataforma de gerenciamento de coleção e leitura.
- Catálogo global com contribuições moderadas.
- Produto com recursos sociais, empréstimos e gamificação conforme escopo aprovado.
- Produto com plano gratuito e recursos pagos, cuja matriz completa ainda será especificada.

## 1.3 O que o produto não é (escopo inicial)

- Não é uma plataforma de filmes, música ou jogos.
- Não deve implementar um `GenericItem` genérico para qualquer tipo de mídia no MVP.
- Não usa Next.js como frontend.
- Não usa microserviços desde o início.
- Não deve depender de Redis, filas externas ou observabilidade paga sem necessidade comprovada.
- Não deve expor chaves administrativas no aplicativo.
- Não deve permitir que telas Flutter acessem diretamente o banco para executar regras críticas.
- Mensagens privadas foram adiadas.

---

# 2. Plataformas, linguagens e stack

## 2.1 Cliente

**Aprovado:** Flutter + Dart em um único projeto compartilhado entre Mobile e Web.

- Android e iOS: experiência otimizada para toque.
- Web: layout responsivo próprio para desktop, mouse e teclado.
- Tablet: composição intermediária, aproveitando espaço sem simplesmente ampliar componentes mobile.
- Mesma autenticação, domínio, permissões e regras funcionais nas plataformas.
- Não manter dois frontends independentes.
- Next.js foi descartado.

## 2.2 Backend

**Decisão consolidada mais recente do projeto:** NestJS + TypeScript, organizado como monólito modular, com API REST e documentação OpenAPI. Regras de negócio críticas ficam no backend. A arquitetura deve permitir extração futura de serviços somente se houver justificativa operacional.

> Nota de governança: há registros anteriores de exploração de alternativas de backend em Dart. A decisão consolidada mais recente registrada no planejamento é NestJS + TypeScript. Não reabrir essa decisão por preferência de agente; qualquer revisão exige decisão explícita do proprietário do produto.

## 2.3 Dados e serviços gerenciados

- PostgreSQL gerenciado pelo Supabase.
- Supabase Auth para autenticação.
- Supabase Storage para arquivos e imagens.
- RLS no PostgreSQL.
- Supabase CLI para desenvolvimento local, migrações e validações.
- Edge Functions apenas quando houver caso específico; não duplicar a API NestJS sem motivo.

## 2.4 Bibliotecas e padrões do Flutter

- Provider para gerenciamento de estado, conforme decisões técnicas já discutidas.
- GoRouter para navegação declarativa e rotas protegidas.
- Clean Architecture com separação entre apresentação, domínio e dados.
- Páginas/widgets não devem conter acesso direto ao Supabase nem regra de negócio.
- Controllers coordenam casos de uso e estado de tela.
- Repositories abstraem fontes de dados.
- Datasources implementam acesso concreto a API, Supabase, armazenamento local etc.
- SQLite/Drift foi considerado para persistência local/offline; adoção e escopo precisam ser fechados na especificação de sincronização.

## 2.5 Estrutura de repositório aprovada

```text
meu-acervo/
├── apps/
│   ├── client/                 # Flutter Mobile + Web
│   └── api/                    # NestJS + TypeScript
├── supabase/
│   ├── migrations/
│   ├── seed/
│   └── config.toml
├── docs/
│   ├── product/
│   ├── requirements/
│   ├── architecture/
│   ├── database/
│   ├── api/
│   ├── security/
│   ├── design-ux/
│   ├── infrastructure/
│   ├── agents/
│   └── decisions/
├── tooling/
├── .github/workflows/
├── AGENTS.md
├── README.md
└── .gitignore
```

Não adicionar ferramenta de monorepo sem benefício claro. Não compartilhar artificialmente código Dart e TypeScript. Contratos compartilhados devem vir de OpenAPI e geração de cliente quando apropriado.

---

# 3. Arquitetura lógica

## 3.1 Estilo arquitetural

Monólito modular no backend, aplicação Flutter modular no cliente e PostgreSQL único organizado por schemas de domínio. Os módulos devem ter responsabilidades claras e dependências controladas.

## 3.2 Domínios e schemas PostgreSQL

| Schema | Responsabilidade prevista |
|---|---|
| `catalog` | Obras, edições, volumes, capítulos de referência, autores, editoras, metadados e catálogo global |
| `collection` | Acervos do usuário, exemplares, estantes/locais e movimentações |
| `reading` | Progresso, capítulos lidos, intervalos, sessões, metas e Paginômetro |
| `social` | Perfil, seguidores, feed, publicações, avaliações, comentários e bloqueios |
| `loans` | Empréstimos, recebimento, devolução e histórico |
| `gamification` | Mascotes, XP, níveis, evolução, inventário e recompensas |
| `notifications` | Notificações, preferências e tentativas de entrega |
| `system` | Configurações, auditoria, tarefas internas e recursos administrativos |

Os schemas são limites de organização, não autorização para duplicar entidades. Chaves estrangeiras entre schemas são permitidas e devem preservar integridade referencial.

## 3.3 Comunicação entre módulos

- Chamadas síncronas por interfaces/serviços quando a operação precisa de resposta imediata.
- Eventos internos para efeitos secundários, notificações, atualização de feed e integrações.
- Eventos versionados, payload validado e consumidores idempotentes.
- Avaliar Transactional Outbox nos fluxos em que a gravação do estado e publicação do evento precisam ser atômicas.
- Não introduzir broker externo no início sem necessidade demonstrada.

## 3.4 Background jobs

Inicialmente, tarefas internas persistidas no PostgreSQL e processadas pela própria aplicação/worker simples. Preparar abstração para worker independente ou fila externa no futuro, sem contratar infraestrutura antecipadamente.

## 3.5 Ambientes

- DEV: local, Supabase CLI e dados fictícios.
- STAGING: ambiente separado para homologação integrada, ativado quando necessário.
- PROD: separado, contratado próximo ao lançamento.
- Projetos, bancos, credenciais e secrets independentes.
- Dados reais não devem ser copiados para DEV/STAGING.
- Produção e operações irreversíveis exigem aprovação humana.

## 3.6 Infraestrutura e escala

A estratégia é infraestrutura gerenciada, com Supabase como plataforma principal e preferência por evitar serviços externos. Planejamento de capacidade: até 50 usuários nos primeiros seis meses, crescimento gradual e patamar esperado de até aproximadamente 350; arquitetura preparada para 1.000 contas. Investimento deve ocorrer o mais tarde possível, com evolução orientada por métricas.

A hospedagem da API NestJS é uma pendência técnica a resolver antes de staging/produção. Não presumir que Supabase hospeda uma API NestJS persistente convencional.

---

# 4. Segurança, autenticação e privacidade

## 4.1 Autenticação

- Supabase Auth.
- Flutter envia JWT ao NestJS.
- API valida criptograficamente assinatura, emissor, audiência, expiração e claims necessárias.
- Não confiar em user ID informado no corpo da requisição.

## 4.2 Autorização

- Autorização na API e RLS no PostgreSQL.
- Privilégio mínimo.
- Chaves administrativas/service-role nunca no cliente.
- Consultas feitas com credenciais privilegiadas podem ignorar RLS; o backend precisa aplicar contexto do usuário de forma segura quando a política depender de `auth.uid()`.
- Testar isolamento entre usuários distintos e negação de acesso cruzado.

## 4.3 Dados e arquivos

- Binários fora do PostgreSQL, no Storage.
- Separar arquivos públicos e privados.
- URLs assinadas temporárias para arquivos privados.
- Validar tipo, tamanho, propriedade e autorização dos uploads.
- Logs sem senhas, tokens, chaves ou dados pessoais desnecessários.

## 4.4 Privacidade social

- Feed híbrido: atividades importantes geradas pelo sistema e publicações manuais.
- Opt-out para não publicar atividades automáticas.
- Privacidade configurável por atividade.
- Bloqueios e denúncias no MVP.
- Mensagens privadas adiadas.
- Definir efeitos de bloqueio sobre perfil, feed, comentários, avaliações e empréstimos antes de implementar.

## 4.5 LGPD e ciclo de vida da conta

Política de consentimento, exportação, exclusão, retenção, anonimização e auditoria ainda precisa ser detalhada. Não inventar prazos ou prometer exclusão física imediata antes de definir obrigações legais e dependências de integridade.

---

# 5. Banco de dados: modelo conceitual

O diagrama ER e o dicionário de dados ainda serão produzidos. O modelo deve preservar pelo menos estas distinções:

1. **Obra:** entidade intelectual (ex.: título da série/obra).
2. **Edição:** publicação concreta, com editora, formato, ISBN quando aplicável, idioma e dados editoriais.
3. **Volume:** unidade editorial dentro de uma série/edição, quando aplicável.
4. **Exemplar:** unidade física individual pertencente a um usuário.
5. **Acervo:** agrupamento pessoal criado/gerenciado pelo usuário.
6. **Local/estante:** local físico onde um exemplar está guardado.
7. **Progresso de leitura:** estado do usuário sobre obra/volume/capítulo, independente de possuir exemplar.

## 5.1 Regras já definidas

- Catálogo global separado do acervo individual.
- Edições e exemplares não são a mesma entidade.
- Edições físicas exigem ISBN conforme regra aprovada; itens sem ISBN não devem ser bloqueados automaticamente antes de definir exceções de publicação.
- Cadastro rápido de exemplares por quantidade, com individualização posterior.
- Acervos e itens sem limite funcional estabelecido.
- Integridade referencial, constraints e índices devem refletir regras reais.
- Migrações SQL versionadas; migrações aplicadas são imutáveis.
- Seeds separados por finalidade; nunca executar seeds de desenvolvimento em produção.
- Alterações destrutivas exigem aprovação humana.
- Preferir estratégia Expand and Contract e migrações forward-only.

## 5.2 Estantes e movimentação de exemplares

O histórico indica a necessidade de uma ação para trocar/mover um livro de uma estante para outra. O requisito funcional deve ser tratado como parte do domínio de organização física, mas os detalhes de interação ainda não foram recuperados com precisão.

**Requisito mínimo a especificar:** o usuário deve conseguir alterar o local/estante de um exemplar sem recriar o exemplar, sem perder seus dados e com atualização consistente da localização atual.

**Pontos pendentes antes de implementar:**
- se o movimento ocorre pela tela de detalhes, pela lista/grade ou por ambas;
- se a ação é chamada “Mover”, “Trocar de estante” ou outro rótulo;
- se abre modal, bottom sheet, popover ou tela dedicada;
- como selecionar destino (lista, árvore de locais, busca);
- se permite mover vários exemplares de uma vez;
- se existe histórico de movimentações e desfazer;
- se mover para local vazio é permitido;
- o que acontece com exemplares emprestados.

Não desenhar ou codificar o fluxo final sem fechar esses pontos.

---

# 6. Requisitos funcionais por módulo

## 6.1 Catálogo

**Aprovado:**
- Catálogo global.
- Pesquisa ampla.
- Cadastro manual sempre disponível.
- Sugestões de correção submetidas para aprovação antes de alterar o catálogo global.
- Capa pode ser adicionada manualmente pela galeria ou câmera quando não estiver disponível.
- Livros e quadrinhos/mangás são categorias iniciais; filmes, música, jogos e `GenericItem` fora do escopo inicial.
- Quadrinhos/mangás e livros possuem distinções próprias de domínio.
- Formatos editoriais de mangá incluem Remix, tankōbon/tanko e meio-tanko.

**Pendente:** fontes externas, política de deduplicação, campos completos, fluxo de moderação, direitos de imagem, catálogo de formatos e metadados específicos.

## 6.2 Acervo

**Aprovado:**
- Acervo unificado com livros, mangás e quadrinhos juntos.
- Filtros por categoria.
- Edição física e exemplares individuais distintos.
- Cadastro por quantidade e individualização posterior.
- Acervos e itens sem limite funcional estabelecido.

**Pendente:** campos completos do exemplar, localização, movimentação, estados de conservação, aquisição, avaliação de valor e regras de exclusão/arquivamento.

## 6.3 Leitura

**Aprovado:**
- Ler/acompanhar mangá sem possuir exemplar.
- Plano gratuito: marcação manual granular, incluindo seleção/arraste.
- Módulo pago: automação/operações em lote de intervalos.
- Leitura não linear: marcar capítulo 2 e depois capítulo 80 não marca os capítulos intermediários.
- Preservar lacunas e capítulos individuais.
- Marcar um volume sincroniza os capítulos correspondentes.
- Volume só deve ser considerado concluído quando todos os capítulos associados estiverem lidos; não preencher lacunas implicitamente.

**Pendente:** capítulos especiais, extras, numeração decimal, sessões, releituras, correção retroativa, capítulos sem número e XP associado.

## 6.4 Paginômetro

**Aprovado/definido em discussão:**
- Meta opcional.
- Contabilização automática e manual.
- Widget externo, dinâmico e interativo, com inspiração de interação no Duolingo — sem copiar identidade visual.
- Apresentar páginas totais, páginas lidas e páginas diárias.
- Capítulos sem páginas não devem ser convertidos artificialmente em páginas.

**Propostas técnicas discutidas, não tratar como aprovação sem validação:** deduplicação por intervalos de páginas por obra/leitura; fontes `reader`, `manual` e `imported`; histórico corrigível/offline; estados de widget ativo, pausa, discreto, repouso e retorno; tamanhos pequeno/médio/grande.

**Pendente:** regra de releitura e se releituras contam novamente para estatísticas/metas/XP.

## 6.5 Social

**Aprovado:** feed híbrido, opt-out de atividade automática, privacidade por atividade, bloqueios, denúncias e análise administrativa no MVP. Mensagens privadas adiadas.

**Pendente:** lista exata de recursos MVP (perfil, seguir, publicações, curtidas, comentários, avaliações, resenhas), regras de visibilidade e efeitos de bloqueio.

## 6.6 Empréstimos

**Aprovado:** empréstimos entre usuários; notificação e confirmação de recebimento pelo destinatário; devolução solicitada pelo recebedor e confirmada pelo proprietário; após confirmação, exemplar volta à disponibilidade do proprietário.

**Pendente:** prazos, renovação, atrasos, cancelamento, empréstimos sem conta, lembretes e estados completos.

## 6.7 Mascotes e gamificação

**Aprovado:** catálogo inicial de cinco gatos, cada um com cor, raça, nome e personalidade diferentes; catálogo extensível; IDs permanentes; atribuição aleatória inicial entre mascotes elegíveis; atribuição persistida na conta; novos mascotes não reatribuem mascotes existentes; separar `isActive` de `isAvailableForAssignment`.

A arquitetura deve permitir adicionar mascotes por dados/metadados/assets sem alterar lógica de distribuição, controllers ou telas.

**Pendente:** XP, níveis, evolução, inventário, itens, recompensas, limites e antifraude.

## 6.8 Importação e exportação

**Aprovado:** importação JSON por mesclagem, sem sobrescrever silenciosamente o acervo existente; exportação CSV e JSON no MVP.

**Pendente:** schema de arquivos, prévia, deduplicação, conflitos, validação e comportamento em falha parcial.

## 6.9 Administração e monetização

Administração integrada ao produto foi discutida, incluindo concessão de benefícios, conta proprietária/lifetime, visão de negócio e controle de planos/entitlements/roles/feature flags. A modelagem e as permissões finais devem ser especificadas antes da implementação.

**Pendente:** papéis administrativos, matriz de permissões, concessão/revogação, auditoria, planos, cobrança, benefícios lifetime, métricas e telas de administração.

---

# 7. UI/UX — linguagem visual

## 7.1 Direção estética

**Aprovado:** visual geek híbrido, com identidade própria, paleta neutra, tipografia Space, componentes arredondados e efeitos moderados. Tema claro/escuro deve acompanhar a preferência do sistema (`ThemeMode.system`).

Há registro de paleta proposta/aprovada em conversa de design: verde-limão `#B7E34A`, azul royal `#2457C5`, marfim quente `#F7F3E8`. Validar aplicação final de cada cor em tokens semânticos, estados e contraste antes de congelar o Design System.

Tipografia citada: Space Grotesk e Inter. A definição de uso por hierarquia (títulos, corpo, números, labels) deve ser formalizada nos tokens.

## 7.2 Princípios de UX

- Hierarquia visual clara.
- Navegação consistente entre plataformas.
- Ações frequentes acessíveis sem excesso de menus.
- Feedback imediato para ações que alteram acervo/progresso.
- Confirmação para ações destrutivas ou de impacto relevante.
- Estados vazios que orientem o próximo passo.
- Estados de carregamento, erro, offline e sucesso desenhados explicitamente.
- Acessibilidade: contraste, escala de texto, foco, semântica, teclado e leitores de tela.
- Animações moderadas, funcionais e respeitando redução de movimento.

## 7.3 Tokens ainda necessários

Criar tokens para cores semânticas, superfícies, bordas, elevação, tipografia, espaçamento, raios, ícones, breakpoints, estados, animações e densidade. Não espalhar valores hexadecimais diretamente pelos widgets.

---

# 8. UI/UX — navegação global e modal de menu

## 8.1 Barra inferior

**Decisão aprovada:** navegação principal inferior com:
- botão/entrada **Menu** à esquerda;
- destinos principais **Acervo**, **Leitura** e **Social**;
- espaço/slot personalizável para receber outro botão já existente, por exemplo Perfil ou Mascote;
- configurações acessíveis no canto superior direito.

O slot personalizável deve aceitar apenas destinos previamente habilitados no catálogo de funcionalidades. Não criar um destino arbitrário ou duplicar uma rota.

## 8.2 Menu compacto

**Decisão aprovada:** tocar no botão Menu abre um modal/popover compacto acima do botão, apresentando as demais opções de navegação. A intenção é manter a barra inferior enxuta e deixar destinos secundários acessíveis sem ocupar permanentemente a navegação principal.

**Ainda não recuperado/definido:** dimensões exatas, alinhamento, animação, backdrop, fechamento por toque externo, comportamento em desktop, agrupamento e ordem dos itens, ícones e rótulos exatos. Esses detalhes devem ser desenhados em protótipo e aprovados antes da implementação visual final.

## 8.3 Configurações

Acesso no canto superior direito. Não foi recuperado o inventário final de opções, nem se o botão usa ícone isolado, avatar ou menu contextual. Manter como requisito de posicionamento, não inventar a aparência final.

## 8.4 Ícones

A decisão de quais ícones específicos representam Menu, Acervo, Leitura, Social, Perfil, Mascote, Configurações e ações de exemplar ainda não está documentada com fidelidade suficiente. Definir um conjunto coerente em uma matriz de ícones, com nome, significado, estado ativo/inativo, tamanho, espessura e rótulo acessível.

Não selecionar ícones finais silenciosamente. A biblioteca de ícones e o desenho de cada pictograma precisam ser aprovados no Design System.

---

# 9. UI/UX — Home e saudação

A Home deve exibir o nome do aplicativo e uma saudação personalizada.

**Aprovado:** saudação selecionada de um array inicial de 20 frases, aleatória, contextual ao horário (bom dia, boa tarde, boa noite e boa madrugada), extensível. A seleção não deve seguir uma sequência fixa nem repetir consecutivamente a mesma frase.

O contexto horário deve considerar o fuso local do usuário. A lista de frases e regras de seleção deve ficar em camada de apresentação/configuração, não espalhada nos widgets.

---

# 10. UI/UX — Acervo, grade/lista e navegação de itens

**Aprovado:** acervo unificado contendo livros, mangás e quadrinhos, com filtros por categoria.

Foi discutida uma proposta de alternância entre grade de capas e lista detalhada, mas não há confirmação explícita recuperada de que a opção foi aprovada. Portanto:

- **Proposta pendente:** oferecer visualização em grade e lista.
- **Pendente:** layout de card, metadados exibidos, ações rápidas, ordenação, filtros completos, busca, seleção múltipla e persistência da preferência de visualização.

O design deve diferenciar claramente obra, edição e exemplar. Ações sobre exemplar (mover de estante, emprestar, editar, marcar estado) não podem ser confundidas com ações sobre a obra no catálogo.

---

# 11. UI/UX — movimentar livro entre estantes

Este é um fluxo citado pelo proprietário como detalhe que precisa estar documentado. A necessidade funcional é reconhecida, mas a conversa específica que definiria a interação não foi recuperada por completo.

**Contrato mínimo de UX a produzir:**
1. Identificar qual exemplar está sendo movido.
2. Exibir claramente a localização atual.
3. Permitir escolher uma localização de destino válida.
4. Mostrar o destino escolhido antes de confirmar.
5. Confirmar a mudança sem duplicar ou recriar o exemplar.
6. Atualizar a localização na interface e no banco.
7. Exibir feedback de sucesso ou erro.
8. Tratar exemplar emprestado, indisponível ou com operação concorrente.

**Não decidido:** componente de interação (modal, bottom sheet, popover ou página), seleção simples/múltipla, histórico, desfazer, nomenclatura e animação. Esses pontos ficam como tarefas de prototipação, não como fatos aprovados.

---

# 12. UI/UX — Paginômetro e widget

O Paginômetro deve ser uma experiência visual dinâmica e interativa, apresentada como widget externo ao leitor, com referência de sensação de progresso semelhante à interação de gamificação do Duolingo, sem copiar sua identidade visual.

Informações previstas: páginas totais, páginas lidas e páginas diárias; meta opcional; contagem automática e manual. Capítulos sem paginação não devem ser contabilizados como páginas.

O widget deve ter estados de interação claros e não pode bloquear a leitura. Tamanhos, estados visuais e animações ainda precisam de especificação final. A contagem deve evitar duplicação de páginas quando a mesma faixa for registrada por mais de uma fonte, se a estratégia de intervalos for confirmada.

---

# 13. UI/UX — responsividade e comportamento por plataforma

- Mobile: prioridade para toque, áreas de interação confortáveis, navegação inferior.
- Tablet: aproveitar largura extra, preservar hierarquia e evitar esticar cards.
- Web/desktop: navegação e composição adequadas a mouse/teclado; a barra inferior pode exigir adaptação responsiva, mas a regra de navegação e os destinos devem permanecer consistentes.
- Breakpoints, mudança da navegação inferior para navegação lateral e comportamento do modal Menu em desktop ainda precisam de decisão de design.
- Não criar layouts divergentes que gerem regras ou funcionalidades distintas entre plataformas.

---

# 14. API e contratos

- REST em NestJS.
- OpenAPI como fonte contratual.
- DTOs e validação explícita.
- Erros padronizados e seguros.
- Paginação, filtros e ordenação documentados.
- Idempotência para operações que possam ser repetidas.
- Não expor estrutura interna do banco como API pública.
- Cliente Flutter pode ser gerado a partir do contrato quando conveniente.

**Pendente:** versionamento final, envelope de sucesso/erro, paginação padrão, rate limiting, endpoints por módulo e política de compatibilidade.

---

# 15. Testes, qualidade e CI/CD

**Aprovado:** GitHub Actions + Supabase CLI.

Branches: `main`, `feature/*`, `fix/*`. Agentes trabalham em branches e abrem Pull Requests; não fazem integração direta em `main`.

Checks obrigatórios bloqueiam merge quando falham:

### Flutter
- formatação e análise estática;
- testes unitários;
- widget tests;
- build Web.

### NestJS
- lint;
- TypeScript typecheck;
- testes unitários e de integração;
- build de produção;
- validação OpenAPI.

### Banco/Supabase
- subir ambiente local;
- aplicar migrações em banco limpo;
- testar integridade;
- testar RLS com usuários diferentes;
- validar migrações e seeds.

### Segurança
- secret scanning;
- auditoria de dependências;
- verificação de permissões e arquivos proibidos.

Staging quando necessário. Produção somente com aprovação humana. Segredos protegidos por ambiente; agentes não recebem credenciais de produção. Migrações destrutivas exigem autorização humana. Releases rastreáveis. Build iOS fica para etapa posterior quando houver runner macOS.

---

# 16. Observabilidade e operação

- Priorizar logs, métricas, backups e recursos do Supabase.
- NestJS mantém logging estruturado próprio, pois falhas anteriores ao acesso ao Supabase não aparecerão nos logs do banco.
- Flutter trata erros e mantém logs locais apropriados.
- Correlation/request ID em chamadas e logs.
- Não contratar Sentry, Grafana, Prometheus ou Loki inicialmente.
- Instrumentação pode ser compatível com OpenTelemetry sem contratar uma plataforma.
- Retenção de logs, alertas e limites dependem do plano e devem ser confirmados na especificação operacional.

---

# 17. Importação, exportação, backup e continuidade

- Exportação CSV e JSON no MVP.
- Importação JSON por mesclagem, sem sobrescrever silenciosamente dados existentes.
- A importação deve validar, detectar duplicatas e conflitos, apresentar prévia e produzir relatório de resultado; detalhes do contrato ainda pendentes.
- Backup automático desde o MVP foi recomendado, mas precisa de confirmação explícita como requisito.
- Definir RPO, RTO, retenção e teste periódico de restauração antes do lançamento.

---

# 18. Governança dos agentes de IA

Agentes podem implementar requisitos aprovados, criar testes, corrigir defeitos, refatorar sem alterar contratos, atualizar documentação e abrir PRs.

Agentes não podem, sem aprovação humana:
- alterar stack ou arquitetura;
- mudar regra de negócio;
- ampliar escopo;
- publicar em produção;
- acessar dados reais;
- executar migração destrutiva;
- contratar serviços ou gerar custos;
- alterar secrets ou políticas de produção.

Cada tarefa deve informar requisito, escopo, critérios de aceitação, arquivos afetados, testes, riscos e pendências. Toda alteração deve passar por PR e CI.

---

# 19. Critérios de prontidão antes da produção

A implementação de um módulo só pode começar quando:
1. requisitos do módulo estiverem identificados e classificados;
2. regras de negócio e permissões estiverem claras;
3. estados, fluxos alternativos e erros estiverem documentados;
4. modelo de dados e constraints estiverem definidos;
5. contratos API estiverem definidos;
6. políticas RLS e cenários de autorização estiverem definidos;
7. UI/UX possuir fluxo e protótipo/descrição suficiente;
8. critérios de aceitação forem testáveis;
9. dependências e impactos estiverem registrados.

A fundação técnica pode avançar antes de todos os módulos estarem detalhados, desde que não antecipe decisões funcionais ainda pendentes.

---

# 20. Lista consolidada de pendências prioritárias

## P0 — fechar antes dos contratos/modelos dos módulos

1. Campos bibliográficos e relação obra/edição/volume/capítulo.
2. Campos do exemplar e do acervo.
3. Modelo de estantes/locais e fluxo de movimentação de exemplar.
4. Modelo de capítulos, especiais, numeração e progresso não linear.
5. Regra de releituras e Paginômetro.
6. Perfil, identidade pública, privacidade e ciclo de vida da conta.
7. Matriz final do MVP Social e efeitos de bloqueio.
8. Estados completos e exceções dos empréstimos.
9. Papéis e permissões administrativas.

## P1 — fechar antes da entrega dos módulos correspondentes

10. Matriz Free/Premium, limites, cobrança e downgrade.
11. XP, níveis, mascotes, evolução e inventário.
12. Notificações, preferências, canais e deduplicação.
13. Schema de importação/exportação e resolução de conflitos.
14. Política de backup, restauração, RPO/RTO.
15. Política de valorização do acervo.
16. LGPD, retenção e exclusão de conta.
17. Hospedagem da API antes de staging/produção.

## P2 — design system e detalhes de acabamento

18. Matriz final de ícones e estados.
19. Dimensões, animação e fechamento do modal Menu.
20. Layouts e componentes exatos de grade/lista.
21. Breakpoints e adaptação da navegação em desktop.
22. Tokens de design, acessibilidade e motion.
23. Inventário de telas, empty states, loading, erro e offline.

---

# 21. Registro de decisões resumido

| Tema | Estado |
|---|---|
| Flutter Mobile + Web em projeto único | APROVADO |
| Dart no cliente | APROVADO |
| Next.js | DESCARTADO |
| NestJS + TypeScript no backend | APROVADO na consolidação mais recente |
| Monólito modular + REST + OpenAPI | APROVADO |
| Supabase + PostgreSQL + Auth + Storage + RLS | APROVADO |
| Schemas de domínio listados | APROVADO |
| Provider + GoRouter + Clean Architecture | Diretriz técnica recuperada; formalizar baseline de versões |
| Barra inferior Menu + Acervo + Leitura + Social + slot configurável | APROVADO |
| Menu abre modal/popover compacto acima do botão | APROVADO |
| Configurações no topo direito | APROVADO |
| Slot limitado a destinos habilitados | APROVADO |
| Acervo unificado com filtros de categoria | APROVADO |
| Grade/lista | PROPOSTA pendente de confirmação |
| Ícones exatos | PENDENTE |
| Troca/movimentação de exemplar entre estantes | Requisito identificado; fluxo detalhado PENDENTE |
| Saudação contextual em array extensível de 20 frases | APROVADO |
| Paginômetro widget dinâmico, meta opcional, manual + automático | APROVADO em nível de conceito |
| Progresso não linear e lacunas preservadas | APROVADO |
| Mascotes extensíveis com atribuição persistente | APROVADO |
| Feed híbrido, opt-out e privacidade por atividade | APROVADO |
| Mensagens privadas | ADIADO |
| Bloqueios, denúncias e análise administrativa no MVP | APROVADO |
| Empréstimo com confirmação de recebimento e devolução | APROVADO |
| Importação JSON por mesclagem e exportação CSV/JSON | APROVADO |
| Backup automático desde MVP | PROPOSTA, confirmação pendente |
| GitHub Actions + Supabase CLI | APROVADO |
| Produção exige aprovação humana | APROVADO |

---

# 22. Como este documento será usado

Este documento é a **especificação mestra**. Ele não substitui os artefatos derivados; orienta sua criação.

A próxima etapa é transformar cada módulo em:
1. PRD/requisitos funcionais numerados;
2. fluxos de usuário e estados;
3. especificação visual e protótipos;
4. modelo ER e dicionário de dados;
5. contratos OpenAPI;
6. matriz de autorização/RLS;
7. critérios de aceitação e testes;
8. prompts de implementação por agente.

A produção só começa depois que os requisitos essenciais e os contratos do primeiro módulo estiverem definidos e aprovados. O documento deve ser atualizado a cada decisão, mantendo histórico de versão e status.
