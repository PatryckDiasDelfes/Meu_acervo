begin;

create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;

select plan(8);

select has_schema('catalog');
select has_schema('collection');
select has_schema('reading');
select has_schema('social');
select has_schema('loans');
select has_schema('gamification');
select has_schema('notifications');
select has_schema('system');

select * from finish();

rollback;
