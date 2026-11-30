# ADR-001 — Stack Flutter + NestJS + Supabase

**Data** 2026-11-27
**Status** Aprovado

## Decisão
Flutter para mobile e web. NestJS como API REST. Supabase para autenticação, banco PostgreSQL e storage.

## Motivação
Flutter permite compartilhamento de código entre mobile e web. NestJS oferece estrutura modular em TypeScript. Supabase reduz infraestrutura gerenciada.

## Consequências
- Necessário Flutter 3.50.1 e Node 24.x.
- Supabase como ponto único de falha para auth e banco.
- RLS no PostgreSQL como camada de autorização adicional.
