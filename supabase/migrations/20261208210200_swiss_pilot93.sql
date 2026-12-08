-- Daily Swiss-style pilot: three unrated 3+0 rounds, starting 18:00 UTC.
create table if not exists chess_private.swiss_entries93(day date not null,uid uuid not null references auth.users(id) on delete cascade,joined_at timestamptz not null default now(),primary key(day,uid));
create table if not exists chess_private.swiss_checkin93(day date not null,round_no integer not null check(round_no between 1 and 3),uid uuid not null references auth.users(id) on delete cascade,primary key(day,round_no,uid),foreign key(day,uid) references chess_private.swiss_entries93(day,uid) on delete cascade);
create table if not exists chess_private.swiss_round93(day date not null,round_no integer not null check(round_no between 1 and 3),generated_at timestamptz not null default now(),primary key(day,round_no));
create table if not exists chess_private.swiss_pair93(day date not null,round_no integer not null,a uuid not null references auth.users(id) on delete cascade,b uuid references auth.users(id) on delete cascade,room_id uuid unique references public.chess_rooms(id) on delete cascade,bye boolean not null default false,primary key(day,round_no,a),foreign key(day,round_no) references chess_private.swiss_round93(day,round_no) on delete cascade,check((bye and b is null and room_id is null) or (not bye and b is not null and a<>b and room_id is not null)));
alter table chess_private.swiss_entries93 enable row level security;
alter table chess_private.swiss_checkin93 enable row level security;
alter table chess_private.swiss_round93 enable row level security;
alter table chess_private.swiss_pair93 enable row level security;
revoke all on chess_private.swiss_entries93,chess_private.swiss_checkin93,chess_private.swiss_round93,chess_private.swiss_pair93 from public,anon,authenticated;
create index if not exists swiss93_b on chess_private.swiss_pair93(day,b,round_no);
create or replace function chess_private.swiss_points93(event_day date) returns table(uid uuid,points numeric,games bigint) language sql stable set search_path='' as $$
 with results as (
 select p.a uid,case when p.bye then 1 when r.result='draw' then .5 when (r.result='white' and r.white_id=p.a) or (r.result='black' and r.black_id=p.a) then 1 else 0 end points,case when p.bye then 0 else 1 end games
 from chess_private.swiss_pair93 p left join public.chess_rooms r on r.id=p.room_id where p.day=event_day and (p.bye or (r.result is not null and r.finished_at<((p.day::timestamp+interval '18 hours'+p.round_no*interval '10 minutes') at time zone 'UTC')))
 union all select p.b,case when r.result='draw' then .5 when (r.result='white' and r.white_id=p.b) or (r.result='black' and r.black_id=p.b) then 1 else 0 end,1
 from chess_private.swiss_pair93 p join public.chess_rooms r on r.id=p.room_id where p.day=event_day and r.result is not null and r.finished_at<((p.day::timestamp+interval '18 hours'+p.round_no*interval '10 minutes') at time zone 'UTC')
 ) select e.uid,coalesce(sum(r.points),0),coalesce(sum(r.games),0)::bigint from chess_private.swiss_entries93 e left join results r on r.uid=e.uid where e.day=event_day group by e.uid
$$;
revoke all on function chess_private.swiss_points93(date) from public,anon,authenticated;
create or replace function public.chess_swiss_join93(event_day date) returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();today date:=(now() at time zone 'UTC')::date;
begin
 if event_day is null or event_day<today or event_day>today+1 or now()>=(event_day::timestamp+interval '18 hours') at time zone 'UTC' then raise exception 'Registration closed';end if;
 if not public.chess_release70() then raise exception 'Online play unavailable';end if;
 perform pg_advisory_xact_lock(61001);
 if (select count(*) from chess_private.swiss_entries93 where day=event_day)>=64 and not exists(select 1 from chess_private.swiss_entries93 where day=event_day and uid=u) then raise exception 'Event full';end if;
 insert into chess_private.swiss_entries93(day,uid) values(event_day,u) on conflict do nothing;return true;
end $$;
create or replace function public.chess_swiss_checkin93(event_day date,round_number integer) returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();start_at timestamptz;t timestamptz;rid uuid;
begin
 if event_day is null or round_number is null or round_number not between 1 and 3 then raise exception 'Invalid round';end if;
 perform pg_advisory_xact_lock(61001);t:=clock_timestamp();start_at:=(event_day::timestamp+interval '18 hours'+(round_number-1)*interval '10 minutes') at time zone 'UTC';
 if t<start_at-interval '5 minutes' or t>=start_at then raise exception 'Check-in is not open';end if;
 if not exists(select 1 from chess_private.swiss_entries93 where day=event_day and uid=u) then raise exception 'Register first';end if;
 select id into rid from public.chess_rooms where u in(white_id,black_id) and status='playing' and result is null order by updated_at desc limit 1;
 if rid is not null and not public.chess_room_flag(rid) then raise exception 'Finish your current chess match first';end if;
 if exists(select 1 from chess_private.queue70 where user_id=u and room_id is null and touched>t-interval '30 seconds') or exists(select 1 from public.chess_match_queue where user_id=u and touched>t-interval '30 seconds') then raise exception 'Cancel other matchmaking first';end if;
 insert into chess_private.swiss_checkin93(day,round_no,uid) values(event_day,round_number,u) on conflict do nothing;return true;
end $$;
create or replace function chess_private.swiss_pair_round93(event_day date,round_number integer) returns void language plpgsql security definer set search_path='' as $$
declare t timestamptz;start_at timestamptz;remaining uuid[];first_id uuid;other_id uuid;bye_id uuid;rid uuid;white_player uuid;black_player uuid;
begin
 perform pg_advisory_xact_lock(61001);t:=clock_timestamp();
 start_at:=(event_day::timestamp+interval '18 hours'+(round_number-1)*interval '10 minutes') at time zone 'UTC';
 if t<start_at or t>=start_at+interval '90 seconds' or exists(select 1 from chess_private.swiss_round93 where day=event_day and round_no=round_number) then return;end if;
 insert into chess_private.swiss_round93(day,round_no) values(event_day,round_number);
 select coalesce(array_agg(c.uid order by p.points desc,c.uid),'{}'::uuid[]) into remaining from chess_private.swiss_checkin93 c join chess_private.swiss_points93(event_day) p on p.uid=c.uid join auth.users au on au.id=c.uid
 where c.day=event_day and c.round_no=round_number and au.email_confirmed_at is not null and not au.is_anonymous and (au.banned_until is null or au.banned_until<=t)
 and not exists(select 1 from public.chess_rooms r where c.uid in(r.white_id,r.black_id) and r.status='playing' and r.result is null)
 and not exists(select 1 from chess_private.queue70 q where q.user_id=c.uid and q.room_id is null and q.touched>t-interval '30 seconds')
 and not exists(select 1 from public.chess_match_queue q where q.user_id=c.uid and q.touched>t-interval '30 seconds');
 if cardinality(remaining)>1 and mod(cardinality(remaining),2)=1 then
  select x.uid into bye_id from unnest(remaining) with ordinality as x(uid,ord) where not exists(select 1 from chess_private.swiss_pair93 b where b.day=event_day and b.a=x.uid and b.bye) order by x.ord desc limit 1;
  if bye_id is not null then insert into chess_private.swiss_pair93(day,round_no,a,bye) values(event_day,round_number,bye_id,true);remaining:=array_remove(remaining,bye_id);end if;
 end if;
 while cardinality(remaining)>1 loop
  first_id:=remaining[1];remaining:=array_remove(remaining,first_id);other_id:=null;
  select x.uid into other_id from unnest(remaining) with ordinality as x(uid,ord)
   where not exists(select 1 from chess_private.blocks70 k where (k.user_id=first_id and k.other_id=x.uid) or (k.user_id=x.uid and k.other_id=first_id))
   and not exists(select 1 from chess_private.swiss_pair93 p where p.day=event_day and ((p.a=first_id and p.b=x.uid) or(p.b=first_id and p.a=x.uid))) order by x.ord limit 1;
  if other_id is null then continue;end if;
  remaining:=array_remove(remaining,other_id);
  if random()<.5 then white_player:=first_id;black_player:=other_id;else white_player:=other_id;black_player:=first_id;end if;
  insert into public.chess_rooms(white_id,black_id,status,clock_seconds,white_ms,black_ms,turn_started_at,rated,v7_pool,v7_increment,v7_rated) values(white_player,black_player,'playing',180,180000,180000,t,false,'blitz',0,false) returning id into rid;
  insert into chess_private.swiss_pair93(day,round_no,a,b,room_id) values(event_day,round_number,first_id,other_id,rid);
 end loop;
end $$;
revoke all on function chess_private.swiss_pair_round93(date,integer) from public,anon,authenticated;
create or replace function public.chess_swiss_state93(event_day date) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();today date:=(now() at time zone 'UTC')::date;start_at timestamptz;finish_at timestamptz;t timestamptz:=clock_timestamp();rn int;check_round int;check_start timestamptz;round_start timestamptz;rows jsonb;mine jsonb;checked boolean;joined boolean;generated boolean;
begin
 if event_day is null or event_day<today-7 or event_day>today+1 then raise exception 'Invalid event date';end if;
 start_at:=(event_day::timestamp+interval '18 hours') at time zone 'UTC';finish_at:=start_at+interval '30 minutes';
 joined:=exists(select 1 from chess_private.swiss_entries93 e where e.day=event_day and e.uid=u);
 rn:=case when t<start_at then 0 when t>=finish_at then 4 else 1+floor(extract(epoch from(t-start_at))/600)::int end;
 check_round:=case when rn=0 then 1 when rn between 1 and 2 then rn+1 else null end;
 if check_round is not null then check_start:=start_at+(check_round-1)*interval '10 minutes';end if;
 if rn between 1 and 3 then
  round_start:=start_at+(rn-1)*interval '10 minutes';
  if joined and exists(select 1 from chess_private.swiss_checkin93 c where c.day=event_day and c.round_no=rn and c.uid=u) then perform chess_private.swiss_pair_round93(event_day,rn);end if;
  select jsonb_build_object('room',p.room_id,'bye',p.bye,'complete',p.bye or r.result is not null) into mine from chess_private.swiss_pair93 p left join public.chess_rooms r on r.id=p.room_id where p.day=event_day and p.round_no=rn and u in(p.a,p.b);
 end if;
 generated:=exists(select 1 from chess_private.swiss_round93 r where r.day=event_day and r.round_no=rn);
 checked:=exists(select 1 from chess_private.swiss_checkin93 c where c.day=event_day and c.round_no=check_round and c.uid=u);
 select coalesce(jsonb_agg(to_jsonb(x) order by x.points desc,x.games desc,x.alias),'[]'::jsonb) into rows from(select 'Swiss-'||upper(substr(md5(p.uid::text||event_day::text),1,12)) alias,p.points,p.games,p.uid=u as mine from chess_private.swiss_points93(event_day) p order by points desc,games desc,alias limit 64)x;
 return jsonb_build_object('day',event_day,'server_now',t,'starts_at',start_at,'ends_at',finish_at,'joined',joined,'round',rn,'round_generated',generated,'check_round',check_round,'check_start',check_start,'checked',checked,'checkin_open',coalesce(t>=check_start-interval '5 minutes' and t<check_start,false),'pairing',mine,'standings',rows);
end $$;
revoke all on function public.chess_swiss_join93(date),public.chess_swiss_checkin93(date,integer),public.chess_swiss_state93(date) from public,anon,authenticated;
grant execute on function public.chess_swiss_join93(date),public.chess_swiss_checkin93(date,integer),public.chess_swiss_state93(date) to authenticated;