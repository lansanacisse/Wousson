-- =====================================================================
-- La dernière langue d'un numéro WhatsApp (ADR-056)
--
-- Le robot répond dans la langue du message. Un message qui n'en dit rien
-- (« ok », « 240 », un bouton) prend la dernière langue que le numéro a
-- employée : elle se garde ici, par l'empreinte SHA-256 du numéro, pour un
-- membre relié comme pour un inconnu. La langue du profil, celle de
-- l'application, n'est jamais touchée.
--
-- Aucun accès client : seule la fonction Edge `whatsapp-webhook`
-- (service_role) y touche. Une langue inutilisée 180 jours s'efface.
-- =====================================================================

create table public.whatsapp_languages (
  phone_hash text primary key check (phone_hash ~ '^[0-9a-f]{64}$'),
  locale     text not null check (locale in ('fr', 'en')),
  updated_at timestamptz not null default now()
);

create index whatsapp_languages_updated_idx on public.whatsapp_languages (updated_at);

comment on table public.whatsapp_languages is
  'Dernière langue employée par un numéro WhatsApp, par son empreinte (ADR-056).';

alter table public.whatsapp_languages enable row level security;
alter table public.whatsapp_languages force row level security;

revoke all on public.whatsapp_languages from anon, authenticated;
grant select, insert, update, delete on public.whatsapp_languages to service_role;

-- La purge existante emporte aussi les langues oubliées.
create or replace function public.whatsapp_purge_pending()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_count integer;
begin
  delete from public.whatsapp_pending_entries p where p.expires_at <= now();
  get diagnostics v_count = row_count;
  delete from public.whatsapp_voice_usage u where u.used_at <= now() - interval '24 hours';
  delete from public.whatsapp_languages l where l.updated_at <= now() - interval '180 days';
  return v_count;
end;
$fn$;

revoke all on function public.whatsapp_purge_pending() from public, anon, authenticated;
grant execute on function public.whatsapp_purge_pending() to service_role;
