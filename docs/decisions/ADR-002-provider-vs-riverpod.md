# ADR-002 — Gerenciamento de estado: Provider (atual) vs Riverpod (proposto)

**Data** 2026-11-30
**Status** PENDENTE DE APROVAÇÃO DO PROPRIETÁRIO

## Situação atual
O projeto usa Provider ^6.1.5. Todos os controllers estendem ChangeNotifier.

## Proposta técnica
Documento 07 propõe migração para Riverpod para melhor suporte a testes, invalidação por autenticação e estados assíncronos tipados.

## Impacto da migração
- Reescrever todos os controllers para AsyncNotifier ou Notifier.
- Substituir todos os ChangeNotifierProvider por Provider/AsyncNotifierProvider do Riverpod.
- Estimativa: 2-3 semanas de trabalho.

## Decisão
Aguardando aprovação do proprietário antes de executar.
