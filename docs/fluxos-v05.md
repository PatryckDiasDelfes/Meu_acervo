# Meu Acervo v0.5

- **Capas** ficam privadas por conta e edição. O app aceita câmera ou galeria.
  A API valida JPG, PNG e WebP e salva o resultado como WebP. O ambiente
  local usa arquivos privados e o hospedado usa Supabase Storage.
- **Correções** de edições publicadas ficam em fila de moderação. O moderador
  vê os dados anteriores e sugeridos. Se a edição mudar enquanto uma sugestão
  está pendente, o servidor recusa aplicar uma edição desatualizada.
- **Social** permite curtir, comentar e seguir contas. É possível filtrar
  o feed pelas contas seguidas. A privacidade do post e o bloqueio entre
  contas também valem para as interações.
- **XP** conta cada capítulo uma vez. Os valores iniciais são 1 XP por
  capítulo e 100 XP por nível. Desmarcar e marcar o mesmo capítulo preserva
  a pontuação original.
- **Mercado Pago** oferece checkout Web, cancelamento de renovação e
  confirmação de pagamento por webhook. A ativação exige valores e
  credenciais do ambiente. O checkout de desenvolvimento fica desativado
  até receber configuração de teste.

O [READ.ME.Banco](../READ.ME.Banco) centraliza as variáveis e os comandos.
Os builds nativos podem ser executados manualmente em **Builds nativos**
no GitHub Actions. O build iOS usa um runner macOS com Xcode.
