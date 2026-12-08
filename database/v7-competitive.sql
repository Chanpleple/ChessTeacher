-- V7 competitive schema. Public matchmaking is disabled by default for staged release.
alter table public.chess_rooms add column v7_pool text check(v7_pool in ('bullet','blitz','rapid','classical')),
 add column v7_increment integer not null default 0 check(v7_increment between 0 and 30),
 add column v7_rated boolean not null default false;
alter table public.chess_rooms drop constraint chess_rooms_clock_seconds_check;
alter table public.chess_rooms add constraint chess_rooms_clock_seconds_check check(clock_seconds in(0,60,180,300,600,900,1800));
create table chess_private.queue70(user_id uuid primary key references auth.users on delete cascade, pool text not null, rated boolean not null, queued_at timestamptz not null default clock_timestamp(), touched timestamptz not null default clock_timestamp(), room_id uuid references public.chess_rooms on delete cascade);
create table chess_private.blocks70(user_id uuid references auth.users on delete cascade, other_id uuid references auth.users on delete cascade, primary key(user_id,other_id),check(user_id<>other_id));
create table chess_private.rating70(user_id uuid references auth.users on delete cascade,pool text not null, rating float8 not null default 1500, rd float8 not null default 350, volatility float8 not null default .06,games int not null default 0,updated_at timestamptz not null default now(),primary key(user_id,pool));
create table chess_private.events70(room_id uuid primary key references public.chess_rooms on delete cascade, pool text not null, white_id uuid not null references auth.users on delete cascade,black_id uuid not null references auth.users on delete cascade, result text not null,old_white float8 not null,new_white float8 not null,old_black float8 not null,new_black float8 not null,settled_at timestamptz not null default clock_timestamp());
create table chess_private.rank70(user_id uuid primary key references auth.users on delete cascade, alias text not null unique default ('Player-'||replace(gen_random_uuid()::text,'-','')), enabled boolean not null default false);
alter table chess_private.queue70 enable row level security;
alter table chess_private.blocks70 enable row level security;
alter table chess_private.rating70 enable row level security;
alter table chess_private.events70 enable row level security;
alter table chess_private.rank70 enable row level security;
revoke all on chess_private.queue70,chess_private.blocks70,chess_private.rating70,chess_private.events70,chess_private.rank70 from public,anon,authenticated;
create index queue70_match on chess_private.queue70(pool,rated,touched) where room_id is null;
create index events70_pair on chess_private.events70(white_id,black_id,settled_at);
-- Glicko-2, tau .5, one game per rating period, conservative bounded input and daily inactivity adjustment.
create function chess_private.glicko70(r float8,rd float8,sigma float8,opp float8,ord float8,score float8,days float8 default 0)
returns float8[] language plpgsql immutable set search_path='' as $$
declare mu float8:=(r-1500)/173.7178; phi float8:=least(350.0,sqrt(rd*rd+greatest(0,days)*power(173.7178*sigma,2)))/173.7178;
 om float8:=(opp-1500)/173.7178; op float8:=ord/173.7178; g float8; e float8; v float8; delta float8; a float8:=ln(sigma*sigma); lo float8; hi float8; mid float8; f_lo float8; f_mid float8; x float8; f float8; ns float8; np float8; nm float8;
begin
 g:=1/sqrt(1+3*op*op/(pi()*pi())); e:=1/(1+exp(-g*(mu-om))); e:=greatest(1e-12,least(1-1e-12,e)); v:=1/(g*g*e*(1-e)); delta:=v*g*(score-e);
 -- bracket root of Glickman's volatility equation; bisection is robust.
 lo:=a-32; hi:=a+32;
 for i in 1..100 loop
 mid:=(lo+hi)/2; x:=exp(mid);
 f_mid:=x*(delta*delta-phi*phi-v-x)/(2*power(phi*phi+v+x,2))-(mid-a)/.25;
 if f_mid>0 then lo:=mid; else hi:=mid; end if;
 exit when hi-lo<1e-7;
 end loop;
 ns:=exp((lo+hi)/4); np:=1/sqrt(1/(phi*phi+ns*ns)+1/v); nm:=mu+np*np*g*(score-e);
 return array[greatest(100.0,least(3000.0,1500+173.7178*nm)),greatest(30.0,least(350.0,173.7178*np)),greatest(.01,least(.2,ns))];
end $$;
create function chess_private.increment70() returns trigger language plpgsql set search_path='' as $$
begin
 if new.v7_pool is not null and cardinality(new.moves)=cardinality(old.moves)+1 then
 if mod(cardinality(old.moves),2)=0 then new.white_ms:=new.white_ms+new.v7_increment*1000;else new.black_ms:=new.black_ms+new.v7_increment*1000;end if;
 end if;return new;
end $$;
create trigger chess_increment70 before update of moves on public.chess_rooms for each row execute function chess_private.increment70();
create function chess_private.settle70() returns trigger language plpgsql security definer set search_path='' as $$
declare w chess_private.rating70%rowtype;b chess_private.rating70%rowtype; a float8[]; z float8[]; s float8; wd float8; bd float8;
begin
 if new.v7_pool is null or not new.v7_rated or new.result is null or old.result is not null or new.black_id is null or cardinality(new.moves)<8 then return new;end if;
 perform pg_advisory_xact_lock(70002);
 if exists(select 1 from chess_private.events70 where room_id=new.id) or
 (select count(*) from chess_private.events70 q where q.settled_at>=date_trunc('day',now() at time zone 'UTC') at time zone 'UTC' and ((q.white_id=new.white_id and q.black_id=new.black_id) or (q.white_id=new.black_id and q.black_id=new.white_id)))>=3 then return new;end if;
 insert into chess_private.rating70(user_id,pool) values(new.white_id,new.v7_pool),(new.black_id,new.v7_pool) on conflict do nothing;
 select * into w from chess_private.rating70 where user_id=new.white_id and pool=new.v7_pool;
 select * into b from chess_private.rating70 where user_id=new.black_id and pool=new.v7_pool;
 s:=case new.result when 'white' then 1 when 'black' then 0 else .5 end;
 wd:=greatest(0,extract(epoch from(now()-w.updated_at))/86400);bd:=greatest(0,extract(epoch from(now()-b.updated_at))/86400);
 a:=chess_private.glicko70(w.rating,w.rd,w.volatility,b.rating,least(350.0,sqrt(b.rd*b.rd+bd*power(173.7178*b.volatility,2))),s,wd);
 z:=chess_private.glicko70(b.rating,b.rd,b.volatility,w.rating,least(350.0,sqrt(w.rd*w.rd+wd*power(173.7178*w.volatility,2))),1-s,bd);
 update chess_private.rating70 set rating=a[1],rd=a[2],volatility=a[3],games=games+1,updated_at=now() where user_id=w.user_id and pool=w.pool;
 update chess_private.rating70 set rating=z[1],rd=z[2],volatility=z[3],games=games+1,updated_at=now() where user_id=b.user_id and pool=b.pool;
 insert into chess_private.events70(room_id,pool,white_id,black_id,result,old_white,new_white,old_black,new_black) values(new.id,new.v7_pool,new.white_id,new.black_id,new.result,w.rating,a[1],b.rating,z[1]);return new;
end $$;
create trigger chess_settle70 after update of result on public.chess_rooms for each row execute function chess_private.settle70();
-- Initial self-assessed skill is applied once to each pool. Metadata is never used for authorization.
create function chess_private.ensure_ratings70(u uuid) returns void language plpgsql security definer set search_path='' as $$
declare initial float8;
begin
 select case raw_user_meta_data->>'chess_skill' when 'new' then 400 when 'beginner' then 800 when 'intermediate' then 1200 when 'advanced' then 1600 else 1200 end into initial from auth.users where id=u;
 if initial is null then raise exception 'Account unavailable';end if;
 insert into chess_private.rating70(user_id,pool,rating) select u,p,initial from unnest(array['bullet','blitz','rapid','classical']) p on conflict do nothing;
end $$;
revoke all on function chess_private.ensure_ratings70(uuid) from public,anon,authenticated;
-- Production release switch: disabled by default; only the database operator may enable it.
create table chess_private.release70(singleton boolean primary key default true check(singleton),public_enabled boolean not null default false);
alter table chess_private.release70 enable row level security;
revoke all on chess_private.release70 from public,anon,authenticated;
insert into chess_private.release70(singleton,public_enabled) values(true,false);
create function public.chess_release70() returns boolean language plpgsql stable security definer set search_path='' as $$
begin perform chess_private.verified_chess_user();return coalesce((select public_enabled from chess_private.release70 where singleton),false);end $$;
revoke all on function public.chess_release70() from public,anon,authenticated;
grant execute on function public.chess_release70() to authenticated;

-- Explicit opt-in via queue search, generated pseudonyms only, no messaging or user directory.
create function public.chess_search70(mode text,is_rated boolean) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); other uuid; rid uuid; base int; inc int; myrating float8; waited float8; t timestamptz:=clock_timestamp();
begin
 if mode is null or mode not in('bullet','blitz','rapid','classical') or is_rated is null then raise exception 'Invalid mode';end if;
 base:=case mode when 'bullet' then 60 when 'blitz' then 180 when 'rapid' then 600 else 1800 end;
 inc:=case mode when 'bullet' then 1 when 'blitz' then 2 when 'rapid' then 5 else 10 end;
 perform pg_advisory_xact_lock(61001);
 if not public.chess_release70() then raise exception 'Public matchmaking is not enabled yet';end if;
 perform chess_private.ensure_ratings70(u);
 select id into rid from public.chess_rooms where u in(white_id,black_id) and status='playing' and result is null order by updated_at desc limit 1;
 if rid is not null then
 if not public.chess_room_flag(rid) then return rid;end if;rid:=null;
 end if;
 delete from chess_private.queue70 where touched<t-interval '30 seconds';
 if exists(select 1 from chess_private.queue70 where user_id=u and touched>t-interval '1 second') then return null;end if;
 if exists(select 1 from public.chess_match_queue where user_id=u and touched>t-interval '30 seconds') then raise exception 'Cancel friend matchmaking first';end if;
 insert into chess_private.queue70(user_id,pool,rated) values(u,mode,is_rated) on conflict(user_id) do update set pool=excluded.pool,rated=excluded.rated,queued_at=case when queue70.pool=excluded.pool and queue70.rated=excluded.rated and queue70.room_id is null then queue70.queued_at else clock_timestamp() end,touched=clock_timestamp(),room_id=null;
 select coalesce((select rating from chess_private.rating70 where user_id=u and pool=mode),1500) into myrating;
 select greatest(0,extract(epoch from(t-queued_at))) into waited from chess_private.queue70 where user_id=u;
 select q.user_id into other from chess_private.queue70 q
 join auth.users au on au.id=q.user_id and au.email_confirmed_at is not null and not au.is_anonymous
 left join chess_private.rating70 rr on rr.user_id=q.user_id and rr.pool=mode
 where q.user_id<>u and q.pool=mode and q.rated=is_rated and q.room_id is null and q.touched>t-interval '30 seconds'
 and not exists(select 1 from chess_private.blocks70 b where (b.user_id=u and b.other_id=q.user_id) or (b.user_id=q.user_id and b.other_id=u))
 and not exists(select 1 from public.chess_rooms r where q.user_id in(r.white_id,r.black_id) and r.status='playing' and r.result is null)
 and not exists(select 1 from public.chess_match_queue f where f.user_id=q.user_id and f.touched>t-interval '30 seconds')
 and abs(coalesce(rr.rating,1500)-myrating)<=least(600,150+10*greatest(0,least(waited,extract(epoch from(t-q.queued_at)))))
 order by abs(coalesce(rr.rating,1500)-myrating),q.queued_at limit 1;
 if other is null then return null;end if;
 insert into public.chess_rooms(white_id,black_id,status,clock_seconds,white_ms,black_ms,turn_started_at,rated,v7_pool,v7_increment,v7_rated)
 values(case when random()<.5 then u else other end,null,'waiting',base,base*1000,base*1000,null,false,mode,inc,is_rated) returning id into rid;
 update public.chess_rooms set black_id=case when white_id=u then other else u end,status='playing',turn_started_at=clock_timestamp() where id=rid;
 update chess_private.queue70 set room_id=rid,touched=t where user_id in(u,other);return rid;
end $$;
create function public.chess_cancel70() returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();rid uuid;
begin perform pg_advisory_xact_lock(61001);select room_id into rid from chess_private.queue70 where user_id=u;delete from chess_private.queue70 where user_id=u;return rid;end $$;
create function public.chess_snapshot70(room uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();r public.chess_rooms%rowtype;
begin select * into r from public.chess_rooms where id=room and u in(white_id,black_id);if not found then raise exception 'Room unavailable';end if;
return to_jsonb(r)||jsonb_build_object('server_now',clock_timestamp());end $$;
create function public.chess_block70(room uuid, enabled boolean) returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();other uuid;
begin perform pg_advisory_xact_lock(61001);select case when white_id=u then black_id else white_id end into other from public.chess_rooms where id=room and u in(white_id,black_id) and v7_pool is not null;
if other is null or enabled is null then raise exception 'Room unavailable';end if;
if enabled then insert into chess_private.blocks70 values(u,other) on conflict do nothing;else delete from chess_private.blocks70 where user_id=u and other_id=other;end if;return enabled;end $$;
create function public.chess_my_ratings70() returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();
begin perform chess_private.ensure_ratings70(u);return coalesce((select jsonb_agg(jsonb_build_object('pool',pool,'rating',round(rating::numeric),'rd',round(rd::numeric),'games',games)) from chess_private.rating70 where user_id=u),'[]'::jsonb);end $$;
create function public.chess_rank_opt70(enabled boolean) returns text language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();a text;
begin if enabled is null then raise exception 'Invalid preference';end if;insert into chess_private.rank70(user_id,enabled) values(u,enabled) on conflict(user_id) do update set enabled=excluded.enabled returning alias into a;return a;end $$;
create function public.chess_leaderboard70(mode text,season boolean) returns table(alias text,rating int,games bigint,points numeric) language plpgsql security definer set search_path='' as $$
begin perform chess_private.verified_chess_user();if mode is null or mode not in('bullet','blitz','rapid','classical') or season is null then raise exception 'Invalid mode';end if;
return query select p.alias,round(r.rating)::int,case when season then coalesce(s.games,0) else r.games::bigint end,case when season then coalesce(s.points,0) else null::numeric end
from chess_private.rank70 p join chess_private.rating70 r on r.user_id=p.user_id and r.pool=mode
left join lateral(select count(*) games,sum(case when e.result='draw' then .5 when (e.white_id=p.user_id and e.result='white') or (e.black_id=p.user_id and e.result='black') then 1 else 0 end) points from chess_private.events70 e where e.pool=mode and p.user_id in(e.white_id,e.black_id) and e.settled_at>=date_trunc('quarter',now() at time zone 'UTC') at time zone 'UTC') s on true
where p.enabled and r.games>=10 and (not season or s.games>0)
order by case when season then s.points else r.rating::numeric end desc,p.alias limit 100;
end $$;
revoke all on function chess_private.glicko70(float8,float8,float8,float8,float8,float8,float8),chess_private.increment70(),chess_private.settle70() from public,anon,authenticated;
revoke all on function public.chess_search70(text,boolean),public.chess_cancel70(),public.chess_snapshot70(uuid),public.chess_block70(uuid,boolean),public.chess_my_ratings70(),public.chess_rank_opt70(boolean),public.chess_leaderboard70(text,boolean) from public,anon,authenticated;
grant execute on function public.chess_search70(text,boolean),public.chess_cancel70(),public.chess_snapshot70(uuid),public.chess_block70(uuid,boolean),public.chess_my_ratings70(),public.chess_rank_opt70(boolean),public.chess_leaderboard70(text,boolean) to authenticated;

-- Public games never generate a direct rematch invitation to a stranger.
create function chess_private.no_public_rematch70() returns trigger language plpgsql set search_path='' as $$
begin
 if new.rematch_of is not null and exists(select 1 from public.chess_rooms where id=new.rematch_of and v7_pool is not null) then raise exception 'Public games use matchmaking, not direct rematches';end if;
 return new;
end $$;
create trigger chess_no_public_rematch70 before insert or update of rematch_of on public.chess_rooms for each row execute function chess_private.no_public_rematch70();
revoke all on function chess_private.no_public_rematch70() from public,anon,authenticated;
create function public.chess_report70(room uuid,reason text) returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();
begin
 if reason is null or reason not in('engine_assistance','unusual_play','other') then raise exception 'Invalid report';end if;
 if not exists(select 1 from public.chess_rooms r where r.id=room and u in(r.white_id,r.black_id) and r.black_id is not null and (r.result is not null or r.status='resigned')) then raise exception 'Report a completed game only';end if;
 perform pg_advisory_xact_lock(70003);
 if exists(select 1 from public.chess_fairplay_reports f where f.room_id=room and f.reporter=u) then return true;end if;
 if (select count(*) from public.chess_fairplay_reports f where f.reporter=u and f.created_at>now()-interval '24 hours')>=10 then raise exception 'Daily report limit reached';end if;
 insert into public.chess_fairplay_reports(room_id,reporter,reason) values(room,u,reason);return true;
end $$;
revoke all on function public.chess_report70(uuid,text) from public,anon,authenticated;
grant execute on function public.chess_report70(uuid,text) to authenticated;

create function public.chess_my_history70() returns table(pool text,old_rating int,new_rating int,settled_at timestamptz) language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();
begin return query select e.pool,round(case when e.white_id=u then e.old_white else e.old_black end)::int,round(case when e.white_id=u then e.new_white else e.new_black end)::int,e.settled_at from chess_private.events70 e where u in(e.white_id,e.black_id) order by e.settled_at desc limit 100;end $$;
revoke all on function public.chess_my_history70() from public,anon,authenticated;
grant execute on function public.chess_my_history70() to authenticated;
-- Keep the existing RPC compatible without allowing it to bypass the report quota.
create or replace function public.chess_report_game(room uuid,reason text) returns void language plpgsql security definer set search_path='' as $$
begin perform public.chess_report70(room,reason);end $$;
