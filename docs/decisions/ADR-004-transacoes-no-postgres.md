# ADR-004 — Transações de empréstimo e exclusão de conta

**Data** 2026-11-30
**Status** Implementado

## Decisão

Criar e atualizar empréstimos por funções SQL. A função valida a conta e a etapa, usa os bloqueios existentes, mantém a repetição idempotente e grava auditoria na mesma transação. A API comunica conflitos por HTTP 409.

A exclusão de conta recusa empréstimos ativos como proprietário. A API verifica o bloqueio antes de remover capas no Storage. A função revalida a condição e preserva a limpeza de dados, a exclusão efetiva no Auth e a revogação da conta.

A leitura de auditoria fica disponível ao papel privilegiado do Supabase. A gravação ocorre pelas funções transacionais. A resolução de disputas e a geração de recibos ainda precisam de fluxos próprios.

## Dependência do modelo ER

Seis tabelas listadas na Tarefa 7 aguardam os campos, vínculos e regras de acesso do Documento 08.

| Tabela | Definição pendente |
| --- | --- |
| `system.valuation_sources` | Metadados e vínculo com estimativas. A migração de estimativas usa o campo textual do plano. |
| `gamification.mascot_item_catalog` | Campos e regras dos itens de mascote. |
| `gamification.mascot_inventory` | Vínculo com a atribuição de mascote, quantidades e acesso. |
| `gamification.mascot_consumptions` | Regras de consumo, vínculo com inventário e retenção. |
| `catalog.catalog_change_suggestions` | Relação e eventual migração do fluxo atual em `catalog.correction_requests`. |
| `system.profile_preferences` | Campos, padrões e relação com as preferências atuais. |
