begin;
create table if not exists chess_private.arena90 (
  day date not null, user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(), primary key(day,user_id)
);
alter table chess_private.arena90 enable row level security;
revoke all on chess_private.arena90 from public, anon, authenticated;
create table if not exists chess_private.region90 (
 user_id uuid primary key references auth.users(id) on delete cascade,
 region text not null check(region in ('Europe','Asia','Africa','North America','South America','Oceania'))
);
alter table chess_private.region90 enable row level security;
revoke all on chess_private.region90 from public, anon, authenticated;
create or replace function public.chess_queue_count90() returns bigint
language plpgsql security definer set search_path='' as $$
begin perform chess_private.verified_chess_user();
 return (select count(*) from chess_private.queue70 q where q.room_id is null and q.touched > now()-interval '30 seconds');
end $$;
create or replace function public.chess_arena_join90() returns boolean
language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); d date:=(now() at time zone 'UTC')::date;
begin insert into chess_private.arena90(day,user_id) values(d,u) on conflict do nothing; return true; end $$;
create or replace function public.chess_arena90() returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); d date:=(now() at time zone 'UTC')::date; finish timestamptz:=((d+1)::timestamp at time zone 'UTC'); rows jsonb;
begin
 select coalesce(jsonb_agg(to_jsonb(t) order by t.points desc,t.games desc,t.alias),'[]'::jsonb) into rows from (
 select 'Arena-'+upper(substr(md5(a.user_id::text||d::text),1,12)) as alias,
 coalesce(sum(case when e.result='draw' then .5 when (e.white_id=a.user_id and e.result='white') or (e.black_id=a.user_id and e.result='black') then 1 else 0 end),0) as points,
 count(e.room_id) as games, a.user_id=u as mine
 from chess_private.arena90 a left join chess_private.events70 e on e.pool='blitz' and a.user_id in(e.white_id,e.black_id) and e.settled_at>=a.joined_at and e.settled_at<finish and exists(select 1 from public.chess_rooms r where r.id=e.room_id and r.created_at>=a.joined_at)
 where a.day=d group by a.user_id order by points desc,games desc,alias limit 100) t;
 return jsonb_build_object('day',d,'ends_at',finish,'joined',exists(select 1 from chess_private.arena90 a where a.day=d and a.user_id=u),'standings',rows);
end $$;
create or replace function public.chess_region90(region text) returns boolean
language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();
begin
 if region is null or region='' then delete from chess_private.region90 where user_id=u;
 elsif region not in ('Europe','Asia','Africa','North America','South America','Oceania') then raise exception 'Invalid region';
 else insert into chess_private.region90(user_id,region) values(u,region) on conflict(user_id) do update set region=excluded.region; end if;
 return true;
end $$;
create or replace function public.chess_regional90(mode text, area text) returns table(alias text,rating integer,games bigint)
language plpgsql security definer set search_path='' as $$
begin perform chess_private.verified_chess_user(); if mode not in ('bullet','blitz','rapid','classical') or area not in ('Europe','Asia','Africa','North America','South America','Oceania') then raise exception 'Invalid selection'; end if;
 return query select p.alias,round(r.rating)::int,r.games::bigint from chess_private.rank70 p join chess_private.rating70 r on r.user_id=p.user_id and r.pool=mode join chess_private.region90 a on a.user_id=p.user_id where a.region=area and p.enabled and r.games>=10 order by r.rating desc,p.alias limit 100;
end $$;
revoke all on function public.chess_queue_count90(), public.chess_arena_join90(), public.chess_arena90(), public.chess_region90(text), public.chess_regional90(text,text) from public, anon, authenticated;
grant execute on function public.chess_queue_count90(), public.chess_arena_join90(), public.chess_arena90(), public.chess_region90(text), public.chess_regional90(text,text) to authenticated;
commit;