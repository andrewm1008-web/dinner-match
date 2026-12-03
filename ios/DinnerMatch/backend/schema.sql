-- Dinner Match: pairing by share code.
-- Paste this whole file into Supabase → SQL Editor → New query, then Run.
--
-- The tables are locked (row level security on, no policies), so the app's
-- public key cannot list or read them directly. Everything goes through the
-- functions below, and each one needs the pair's code.

create table if not exists dm_members (
  code       text not null,
  member     uuid not null,
  name       text not null default '',
  joined_at  timestamptz not null default now(),
  primary key (code, member)
);

create table if not exists dm_swipes (
  code       text not null,
  member     uuid not null,
  recipe     text not null,
  verdict    text not null check (verdict in ('yes', 'up', 'no')),
  updated_at timestamptz not null default now(),
  primary key (code, member, recipe),
  foreign key (code, member) references dm_members (code, member) on delete cascade
);

-- One shared shopping list per pair. "version" goes up by one on every save,
-- so two phones can tell when the other one has changed it.
create table if not exists dm_lists (
  code       text primary key,
  data       jsonb not null default '{}'::jsonb,
  version    bigint not null default 0,
  updated_at timestamptz not null default now()
);

alter table dm_members enable row level security;
alter table dm_swipes  enable row level security;
alter table dm_lists   enable row level security;

-- Join (or create) a pair. At most two people per code.
create or replace function dm_join(p_code text, p_member uuid, p_name text, p_create boolean)
returns text language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if p_code !~ '^[A-Z2-9]{6}$' then return 'bad_code'; end if;
  select count(*) into n from dm_members where code = p_code;
  if p_create and n > 0 and not exists (select 1 from dm_members where code = p_code and member = p_member) then
    return 'taken';
  end if;
  if not p_create and n = 0 then return 'not_found'; end if;
  if n >= 2 and not exists (select 1 from dm_members where code = p_code and member = p_member) then
    return 'full';
  end if;
  insert into dm_members (code, member, name) values (p_code, p_member, left(p_name, 40))
    on conflict (code, member) do update set name = excluded.name;
  return 'ok';
end $$;

-- Record swipes (an array of {recipe, verdict}); verdict null removes it.
create or replace function dm_swipe(p_code text, p_member uuid, p_swipes jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare s jsonb;
begin
  if not exists (select 1 from dm_members where code = p_code and member = p_member) then return; end if;
  for s in select * from jsonb_array_elements(p_swipes) loop
    if s->>'verdict' is null then
      delete from dm_swipes where code = p_code and member = p_member and recipe = s->>'recipe';
    else
      insert into dm_swipes (code, member, recipe, verdict) values (p_code, p_member, s->>'recipe', s->>'verdict')
        on conflict (code, member, recipe) do update set verdict = excluded.verdict, updated_at = now();
    end if;
  end loop;
end $$;

-- Everything about the pair except your own swipes.
create or replace function dm_state(p_code text, p_member uuid)
returns jsonb language sql security definer set search_path = public as $$
  select case when not exists (select 1 from dm_members where code = p_code and member = p_member) then null
  else jsonb_build_object(
    'partner', (select name from dm_members where code = p_code and member <> p_member limit 1),
    'swipes', coalesce((select jsonb_object_agg(recipe, verdict) from dm_swipes
                        where code = p_code and member <> p_member), '{}'::jsonb))
  end
$$;

-- Leave a pair and delete your swipes. The list goes when nobody is left.
create or replace function dm_leave(p_code text, p_member uuid)
returns void language sql security definer set search_path = public as $$
  delete from dm_members where code = p_code and member = p_member;
  delete from dm_lists where code = p_code and not exists (select 1 from dm_members where code = p_code);
$$;

-- The pair's shopping list: {data, version}, or null if you're not in the pair.
create or replace function dm_list_get(p_code text, p_member uuid)
returns jsonb language sql security definer set search_path = public as $$
  select case when not exists (select 1 from dm_members where code = p_code and member = p_member) then null
  else coalesce((select jsonb_build_object('data', data, 'version', version) from dm_lists where code = p_code),
                jsonb_build_object('data', '{}'::jsonb, 'version', 0))
  end
$$;

-- Save the list if nobody else changed it since p_base. Otherwise send back
-- theirs ({ok: false, data, version}) so the phone can combine the two and retry.
create or replace function dm_list_put(p_code text, p_member uuid, p_data jsonb, p_base bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare cur dm_lists;
begin
  if not exists (select 1 from dm_members where code = p_code and member = p_member) then return null; end if;
  if length(p_data::text) > 200000 then return jsonb_build_object('ok', false, 'error', 'too_big'); end if;
  insert into dm_lists (code) values (p_code) on conflict (code) do nothing;
  select * into cur from dm_lists where code = p_code for update;
  if cur.version <> p_base then
    return jsonb_build_object('ok', false, 'data', cur.data, 'version', cur.version);
  end if;
  update dm_lists set data = p_data, version = cur.version + 1, updated_at = now() where code = p_code;
  return jsonb_build_object('ok', true, 'version', cur.version + 1);
end $$;

grant execute on function dm_join(text, uuid, text, boolean), dm_swipe(text, uuid, jsonb),
  dm_state(text, uuid), dm_leave(text, uuid), dm_list_get(text, uuid),
  dm_list_put(text, uuid, jsonb, bigint) to anon;
