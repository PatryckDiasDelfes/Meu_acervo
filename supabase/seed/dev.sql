-- Registros fictícios para desenvolvimento local.
insert into catalog.works(id, title, category) values
  ('51b814be-5c8d-4aca-8bca-ba55ce244e01', 'A Biblioteca das Marés', 'book'),
  ('51b814be-5c8d-4aca-8bca-ba55ce244e02', 'Horizonte de Papel', 'manga'),
  ('51b814be-5c8d-4aca-8bca-ba55ce244e03', 'Cartógrafos da Lua', 'comic')
on conflict (id) do nothing;

insert into catalog.editions(id, work_id, label, publisher) values
  ('61b814be-5c8d-4aca-8bca-ba55ce244e01', '51b814be-5c8d-4aca-8bca-ba55ce244e01', '1ª edição', 'Cais Editorial'),
  ('61b814be-5c8d-4aca-8bca-ba55ce244e02', '51b814be-5c8d-4aca-8bca-ba55ce244e02', 'Tankōbon · Vol. 1', 'Nuvem Editorial'),
  ('61b814be-5c8d-4aca-8bca-ba55ce244e03', '51b814be-5c8d-4aca-8bca-ba55ce244e02', 'Remix · Vol. 1', 'Nuvem Editorial'),
  ('61b814be-5c8d-4aca-8bca-ba55ce244e04', '51b814be-5c8d-4aca-8bca-ba55ce244e03', 'Volume único', 'Linha Editorial')
on conflict (id) do nothing;

insert into catalog.chapters(id, work_id, label, position, pages)
select ('71b814be-5c8d-4aca-8bca-' || lpad(n::text, 12, '0'))::uuid,
       '51b814be-5c8d-4aca-8bca-ba55ce244e02', 'Capítulo ' || n, n,
       case when n <= 4 then 20 else null end
from generate_series(1, 80) n
on conflict (id) do nothing;

insert into catalog.volumes(id, edition_id, work_id, label, position) values
  ('81b814be-5c8d-4aca-8bca-ba55ce244e01', '61b814be-5c8d-4aca-8bca-ba55ce244e02', '51b814be-5c8d-4aca-8bca-ba55ce244e02', 'Vol. 1', 1),
  ('81b814be-5c8d-4aca-8bca-ba55ce244e02', '61b814be-5c8d-4aca-8bca-ba55ce244e03', '51b814be-5c8d-4aca-8bca-ba55ce244e02', 'Vol. 1', 1)
on conflict (id) do nothing;

insert into catalog.volume_chapters(volume_id, chapter_id, work_id)
select v.id, c.id, c.work_id
from catalog.volumes v join catalog.chapters c using (work_id)
where v.id in ('81b814be-5c8d-4aca-8bca-ba55ce244e01', '81b814be-5c8d-4aca-8bca-ba55ce244e02')
  and c.position between 1 and case when v.edition_id = '61b814be-5c8d-4aca-8bca-ba55ce244e02' then 2 else 4 end
on conflict do nothing;
