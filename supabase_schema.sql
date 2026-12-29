-- Supabase SQL Editorで全体を実行
create extension if not exists pgcrypto;

create table if not exists public.game_rooms (
 id uuid primary key default gen_random_uuid(),
 room_code text not null unique,
 host_user_id uuid not null,
 status text not null default 'waiting' check(status in ('waiting','playing','finished')),
 duration_minutes int not null default 30,
 shrink_every int not null default 5,
 initial_radius int not null default 1000,
 min_radius int not null default 300,
 started_at timestamptz,
 center_lat double precision,
 center_lng double precision,
 created_at timestamptz not null default now()
);
create table if not exists public.game_players (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.game_rooms(id) on delete cascade,
 user_id uuid not null,
 nickname text not null,
 role text not null default 'runner' check(role in ('runner','oni')),
 caught boolean not null default false,
 share_enabled boolean not null default false,
 lat double precision,
 lng double precision,
 location_updated_at timestamptz,
 created_at timestamptz not null default now(),
 unique(room_id,user_id)
);
create table if not exists public.game_messages (
 id bigint generated always as identity primary key,
 room_id uuid not null references public.game_rooms(id) on delete cascade,
 player_id uuid not null references public.game_players(id) on delete cascade,
 body text not null check(char_length(body) between 1 and 300),
 created_at timestamptz not null default now()
);

create or replace function public.is_room_member(p_room uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.game_players where room_id=p_room and user_id=auth.uid()); $$;
create or replace function public.is_room_host(p_room uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.game_rooms where id=p_room and host_user_id=auth.uid()); $$;

alter table public.game_rooms enable row level security;
alter table public.game_players enable row level security;
alter table public.game_messages enable row level security;

drop policy if exists room_member_read on public.game_rooms;
create policy room_member_read on public.game_rooms for select to authenticated using(public.is_room_member(id));
drop policy if exists player_member_read on public.game_players;
create policy player_member_read on public.game_players for select to authenticated using(public.is_room_member(room_id));
drop policy if exists player_self_update on public.game_players;
create policy player_self_update on public.game_players for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
drop policy if exists message_member_read on public.game_messages;
create policy message_member_read on public.game_messages for select to authenticated using(public.is_room_member(room_id));
drop policy if exists message_member_insert on public.game_messages;
create policy message_member_insert on public.game_messages for insert to authenticated with check(
 public.is_room_member(room_id) and exists(select 1 from public.game_players p where p.id=player_id and p.room_id=room_id and p.user_id=auth.uid())
);

create or replace function public.create_game_room(p_name text,p_role text default 'runner')
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_room public.game_rooms; v_player public.game_players; v_code text;
begin
 if auth.uid() is null then raise exception 'ログインが必要です'; end if;
 v_code:=upper(substr(encode(gen_random_bytes(6),'hex'),1,6));
 insert into public.game_rooms(room_code,host_user_id) values(v_code,auth.uid()) returning * into v_room;
 insert into public.game_players(room_id,user_id,nickname,role) values(v_room.id,auth.uid(),left(coalesce(nullif(trim(p_name),''),'プレイヤー'),16),case when p_role='oni' then 'oni' else 'runner' end) returning * into v_player;
 return jsonb_build_object('room_id',v_room.id,'room_code',v_code,'player_id',v_player.id);
end; $$;

create or replace function public.join_game_room(p_code text,p_name text,p_role text default 'runner')
returns jsonb language plpgsql security definer set search_path=public
as $$
declare v_room public.game_rooms; v_player public.game_players;
begin
 if auth.uid() is null then raise exception 'ログインが必要です'; end if;
 select * into v_room from public.game_rooms where room_code=upper(trim(p_code)) and status<>'finished';
 if not found then raise exception '部屋が見つからないか、終了しています'; end if;
 insert into public.game_players(room_id,user_id,nickname,role) values(v_room.id,auth.uid(),left(coalesce(nullif(trim(p_name),''),'プレイヤー'),16),case when p_role='oni' then 'oni' else 'runner' end)
 on conflict(room_id,user_id) do update set nickname=excluded.nickname
 returning * into v_player;
 return jsonb_build_object('room_id',v_room.id,'player_id',v_player.id,'room_code',v_room.room_code);
end; $$;

create or replace function public.start_game_room(p_room_id uuid,p_duration int,p_shrink_every int,p_initial_radius int,p_min_radius int)
returns void language plpgsql security definer set search_path=public
as $$
declare v_center record;
begin
 if not public.is_room_host(p_room_id) then raise exception '部屋の作成者だけが開始できます'; end if;
 select lat,lng into v_center from public.game_players where room_id=p_room_id and user_id=auth.uid() and share_enabled=true and lat is not null limit 1;
 update public.game_rooms set status='playing',started_at=now(),
 duration_minutes=greatest(5,least(180,p_duration)),
 shrink_every=greatest(5,least(30,p_shrink_every)),
 initial_radius=greatest(200,least(3000,p_initial_radius)),
 min_radius=greatest(100,least(1500,p_min_radius)),
 center_lat=v_center.lat,center_lng=v_center.lng
 where id=p_room_id;
end; $$;

create or replace function public.finish_game_room(p_room_id uuid)
returns void language plpgsql security definer set search_path=public
as $$ begin
 if not public.is_room_host(p_room_id) then raise exception '部屋の作成者だけが終了できます'; end if;
 update public.game_rooms set status='finished' where id=p_room_id;
 update public.game_players set share_enabled=false,lat=null,lng=null,location_updated_at=null where room_id=p_room_id;
end; $$;

grant execute on function public.create_game_room(text,text) to authenticated;
grant execute on function public.join_game_room(text,text,text) to authenticated;
grant execute on function public.start_game_room(uuid,int,int,int,int) to authenticated;
grant execute on function public.finish_game_room(uuid) to authenticated;

-- Realtimeで変更を受信するため、下記3テーブルをSupabase Dashboard > Database > Replicationで有効化:
-- game_rooms, game_players, game_messages
