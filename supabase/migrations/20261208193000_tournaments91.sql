alter table chess_private.queue70 add column if not exists tournament_day date;
create index if not exists queue91_event_match on chess_private.queue70(pool,rated,tournament_day,touched) where room_id is null;
create table if not exists chess_private.tournament_entry91 (
 day date not null, pool text not null check(pool in ('bullet','blitz','rapid','classical')),
 user_id uuid not null references auth.users(id) on delete cascade, joined_at timestamptz not null default now(), primary key(day,pool,user_id)
);
create table if not exists chess_private.tournament_game91 (
 room_id uuid primary key references public.chess_rooms(id) on delete cascade,
 day date not null, pool text not null check(pool in ('bullet','blitz','rapid','classical'))
);
alter table chess_private.tournament_entry91 enable row level security;
alter table chess_private.tournament_game91 enable row level security;
revoke all on chess_private.tournament_entry91,chess_private.tournament_game91 from public,anon,authenticated;
create index if not exists tournament_game91_event on chess_private.tournament_game91(day,pool);
create index if not exists events91_white on chess_private.events70(white_id,settled_at);
create index if not exists events91_black on chess_private.events70(black_id,settled_at);
create or replace function public.chess_tournament_join91(event_day date, mode text) returns boolean
language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); today date:=(now() at time zone 'UTC')::date;
begin
 if event_day is null or event_day<today or event_day>today+1 or mode is null or mode not in ('bullet','blitz','rapid','classical') then raise exception 'Event is not open for registration'; end if;
 if not public.chess_release70() then raise exception 'Public matchmaking unavailable'; end if;
 insert into chess_private.tournament_entry91(day,pool,user_id) values(event_day,mode,u) on conflict do nothing;
 return true;
end $$;
create or replace function public.chess_tournament91(event_day date,mode text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); today date:=(now() at time zone 'UTC')::date; finish timestamptz; standings jsonb; my_points numeric; my_games bigint; joined boolean;
begin
 if event_day is null or event_day<today-7 or event_day>today+1 or mode is null or mode not in ('bullet','blitz','rapid','classical') then raise exception 'Invalid event';end if;
 finish:=((event_day+1)::timestamp at time zone 'UTC');
 with results as (
 select e.white_id as uid,case e.result when 'white' then 1 when 'draw' then .5 else 0 end as points from chess_private.tournament_game91 g join chess_private.events70 e using(room_id) where g.day=event_day and g.pool=mode and e.settled_at<finish
 union all
 select e.black_id,case e.result when 'black' then 1 when 'draw' then .5 else 0 end from chess_private.tournament_game91 g join chess_private.events70 e using(room_id) where g.day=event_day and g.pool=mode and e.settled_at<finish
 ), totals as (select uid,sum(points) points,count(*) games from results group by uid),
 ranking as (select a.user_id,'Player-'||upper(substr(md5(a.user_id::text||event_day::text||mode),1,12)) alias,coalesce(t.points,0) points,coalesce(t.games,0) games from chess_private.tournament_entry91 a left join totals t on t.uid=a.user_id where a.day=event_day and a.pool=mode),
 top_rows as (select alias,points,games,user_id=u as mine from ranking order by points desc,games asc,alias limit 100)
 select (select coalesce(jsonb_agg(to_jsonb(t) order by t.points desc,t.games asc,t.alias),'[]'::jsonb) from top_rows t), (select points from ranking where user_id=u), (select games from ranking where user_id=u), exists(select 1 from ranking where user_id=u)
 into standings,my_points,my_games,joined;
 return jsonb_build_object('day',event_day,'pool',mode,'server_now',now(),'starts_at',event_day::timestamp at time zone 'UTC','ends_at',finish,'joined',joined,'points',coalesce(my_points,0),'games',coalesce(my_games,0),'participants',(select count(*) from chess_private.tournament_entry91 a where a.day=event_day and a.pool=mode),'standings',standings);
end $$;
create or replace function public.chess_room_tournament91(room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); data jsonb;
begin select jsonb_build_object('day',g.day,'pool',g.pool) into data from chess_private.tournament_game91 g join public.chess_rooms r on r.id=g.room_id where r.id=room and u in(r.white_id,r.black_id); return data; end $$;
-- Reuse the production matching algorithm, keeping the existing RPC signature as a wrapper.
do $migration$ declare src text; updated text; begin
 select pg_get_functiondef('public.chess_search70(text,boolean)'::regprocedure) into src;
 updated:=replace(src,'public.chess_search70(mode text, is_rated boolean)','public.chess_search91(mode text, is_rated boolean, event_day date)');
 if updated=src then raise exception 'Unexpected matchmaking signature';end if;
 updated:=replace(updated,'if not public.chess_release70() then raise exception ''Public matchmaking is not enabled yet'';end if;','if not public.chess_release70() then raise exception ''Public matchmaking is not enabled yet'';end if;
 if event_day is not null and (not is_rated or event_day<>(t at time zone ''UTC'')::date or not exists(select 1 from chess_private.tournament_entry91 a where a.day=event_day and a.pool=mode and a.user_id=u)) then raise exception ''Join an active tournament first'';end if;');
 updated:=replace(updated,'insert into chess_private.queue70(user_id,pool,rated) values(u,mode,is_rated)','insert into chess_private.queue70(user_id,pool,rated,tournament_day) values(u,mode,is_rated,event_day)');
 updated:=replace(updated,'set pool=excluded.pool,rated=excluded.rated,queued_at=case when queue70.pool=excluded.pool','set pool=excluded.pool,rated=excluded.rated,tournament_day=excluded.tournament_day,queued_at=case when queue70.tournament_day is not distinct from excluded.tournament_day and queue70.pool=excluded.pool');
 updated:=replace(updated,'and q.pool=mode and q.rated=is_rated and q.room_id is null','and q.pool=mode and q.rated=is_rated and q.tournament_day is not distinct from event_day and q.room_id is null');
 updated:=replace(updated,'and (not is_rated or abs','and (event_day is not null or not is_rated or abs');
 updated:=replace(updated,'order by abs(coalesce(rr.rating,1500)-myrating),q.queued_at','order by case when event_day is null then abs(coalesce(rr.rating,1500)-myrating) else 0 end,q.queued_at');
 updated:=replace(updated,'update chess_private.queue70 set room_id=rid,touched=t','if event_day is not null then insert into chess_private.tournament_game91(room_id,day,pool) values(rid,event_day,mode);end if;
 update chess_private.queue70 set room_id=rid,touched=t');
 if position('q.tournament_day is not distinct from event_day' in updated)=0 or position('insert into chess_private.tournament_game91' in updated)=0 or position('Join an active tournament first' in updated)=0 or position('tournament_day=excluded.tournament_day' in updated)=0 then raise exception 'Expected matchmaking changes missing';end if;
 execute updated;
end $migration$;
create or replace function public.chess_search70(mode text,is_rated boolean) returns uuid
language sql security definer set search_path='' as $$select public.chess_search91(mode,is_rated,null::date)$$;
revoke all on function public.chess_tournament_join91(date,text),public.chess_tournament91(date,text),public.chess_room_tournament91(uuid),public.chess_search91(text,boolean,date),public.chess_search70(text,boolean) from public,anon,authenticated;
grant execute on function public.chess_tournament_join91(date,text),public.chess_tournament91(date,text),public.chess_room_tournament91(uuid),public.chess_search91(text,boolean,date),public.chess_search70(text,boolean) to authenticated;