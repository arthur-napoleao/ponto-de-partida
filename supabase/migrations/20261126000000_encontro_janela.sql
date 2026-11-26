-- Encontros podem ser criados com antecedência.
-- Antes: o link abria na criação e fechava quando chegava a data de qualquer encontro posterior.
-- Agora: cada encontro tem a sua janela, sem depender dos outros.
--   agendado: antes da data do encontro
--   aberto:   do dia do encontro até 6 dias depois (a mesma janela de antes com encontros semanais)
--   fechado:  depois disso
-- "Fechar agora" fecha à mão; "Abrir agora"/"Reabrir" força aberto (inclusive antes da data ou depois da janela).

alter table public.encontros add column if not exists aberto_manual boolean not null default false;

create or replace function public.pdp_encontro_estado(p_id uuid)
returns text language sql stable security definer set search_path = public as $$
  select case
    when e.fechado_em is not null then 'fechado'
    when e.aberto_manual then 'aberto'
    when hoje < e.data then 'agendado'
    when hoje > e.data + 6 then 'fechado'
    else 'aberto' end
  from encontros e, (select (now() at time zone 'America/Sao_Paulo')::date as hoje) h
  where e.id = p_id
$$;
revoke all on function public.pdp_encontro_estado(uuid) from public, anon, authenticated;

create or replace function public.pdp_encontro_aberto(p_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(pdp_encontro_estado(p_id) = 'aberto', false)
$$;
revoke all on function public.pdp_encontro_aberto(uuid) from public, anon, authenticated;

create or replace function public.pdp_encontro(p_slug text)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', e.id, 'nome', e.nome, 'data', e.data, 'tema', e.tema, 'mentor', e.mentor,
    'aberto', pdp_encontro_aberto(e.id), 'estado', pdp_encontro_estado(e.id))
  from encontros e where e.slug = p_slug
$$;
revoke all on function public.pdp_encontro(text) from public;
grant execute on function public.pdp_encontro(text) to anon, authenticated;

create or replace function public.pdp_encontro_fechar(p_senha text, p_id uuid, p_fechar boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not pdp_senha_ok(p_senha) then raise exception 'senha incorreta'; end if;
  update encontros set fechado_em = case when p_fechar then now() end, aberto_manual = not p_fechar where id = p_id;
end $$;
revoke all on function public.pdp_encontro_fechar(text, uuid, boolean) from public;
grant execute on function public.pdp_encontro_fechar(text, uuid, boolean) to anon, authenticated;
