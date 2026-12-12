-- Un œuf est bon ou cassé (ADR-053), seconde des deux migrations : la colonne
-- `egg_collections.dirty` disparaît.
--
-- Plus aucun calcul ne la lit depuis 20261210100000, et la version de
-- l'application en ligne ne l'envoie plus. Lu en production le 12 décembre
-- 2026 : une seule collecte sur 331 porte une valeur non nulle (un œuf, le
-- 18 novembre). Elle disparaît avec la colonne ; ses œufs comptaient déjà
-- comme bons.
--
-- Rien d'autre ne dépend de la colonne que ses deux contraintes : aucune vue,
-- aucune fonction, aucun déclencheur. Elles tombent avec elle et se reposent
-- sous les mêmes noms, sur les seuls cassés.

alter table public.egg_collections
  drop constraint egg_collections_quality_positive,
  drop constraint egg_collections_quality_within_total,
  drop column dirty;

alter table public.egg_collections
  add constraint egg_collections_quality_positive
    check (broken >= 0),
  add constraint egg_collections_quality_within_total
    check (broken <= total_eggs);

comment on column public.egg_collections.broken is
  'Œufs cassés. Produits, donc comptés dans le taux de ponte, mais retranchés du stock d''œufs vendables (ADR-053).';
