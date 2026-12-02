# Reconstrução da interface Stitch

O Documento Mestre de 1 de dezembro de 2026 define as decisões do produto. O ZIP Stitch orienta a composição das telas. A identidade aplicada usa marfim #FFFED0, verde #8FAD15, azul #001489, Space Grotesk e Inter. As telas são implementadas no cliente Flutter existente.

| Referência | Aplicação nesta revisão |
| --- | --- |
| Home, Publicação e Nova publicação | Home com saudação, Paginômetro e feed. Reutilização das ações sociais e dos diálogos de publicação e comentários. |
| Acervo, Detalhes, Novo exemplar e Localizações | Grade e lista sobre os exemplares reais. Capas privadas e ações existentes de edição, estante, cadastro e empréstimo. |
| Leitura e Registrar páginas | Composição do Paginômetro e ações de registro, meta e histórico usando a API de leitura. |
| Empréstimos e Emprestar livro | Uso das telas e transições existentes com o tema compartilhado. |
| Meu perfil, Perfil de usuário e Configurações | Identidade da própria conta, publicações próprias, seletor de tema e acesso aos controles existentes. |

Os dados e as permissões vêm dos contratos existentes. Feed anônimo, catálogo de terceiros por ISBN, leitor EPUB, localização hierárquica, visibilidade granular, perfis de terceiros e seleção sincronizada de livros em destaque requerem integração própria. O modo de exibição do acervo e o tema são preferências deste dispositivo nesta revisão. A conciliação do Paginômetro continua sendo calculada pela API.

A branch será revisada por PR. Nenhuma alteração de schema ou migração é necessária para esta revisão da interface.
