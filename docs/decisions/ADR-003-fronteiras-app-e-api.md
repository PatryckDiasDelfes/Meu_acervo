# ADR-003 — Fronteiras do aplicativo e da API

**Data** 2026-11-30
**Status** Implementado

## Decisão

Organizar o Flutter por funcionalidade. O ponto de entrada fornece repositórios aos controllers, que chamam casos de uso para operações compostas. Configuração, tema e falhas ficam no núcleo do aplicativo. O mapeamento de falhas usa o status HTTP e o tipo da falha de transporte para preservar as mensagens atuais em português.

Separar módulos NestJS em controllers, serviços e DTOs. Versionar o contrato gerado em `docs/api/openapi.json` e comparar o resultado da exportação na CI.

## Consequências

Mover um controller ou um DTO exige atualizar seus imports. Alterações de contrato exigem uma nova exportação OpenAPI. A proposta de Riverpod continua pendente no ADR-002.
