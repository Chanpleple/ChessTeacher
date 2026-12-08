-- Restricted live pilot; public release remains off. Test accounts are selected by the responsible operator.
create table chess_private.pilot70(user_id uuid primary key references auth.users on delete cascade);
alter table chess_private.pilot70 enable row level security;
revoke all on chess_private.pilot70 from public,anon,authenticated;
CREATE OR REPLACE FUNCTION public.chess_release70()
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin perform chess_private.verified_chess_user();return coalesce((select public_enabled from chess_private.release70 where singleton),false) or exists(select 1 from chess_private.pilot70 where user_id=auth.uid());end $function$;
CREATE OR REPLACE FUNCTION public.chess_search70(mode text, is_rated boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=chess_private.verified_chess_user(); other uuid; rid uuid; base int; inc int; myrating float8; waited float8; t timestamptz:=clock_timestamp();
begin
 if mode is null or mode not in('bullet','blitz','rapid','classical') or is_rated is null then raise exception 'Invalid mode';end if;
 base:=case mode when 'bullet' then 60 when 'blitz' then 180 when 'rapid' then 600 else 1800 end;
 inc:=case mode when 'bullet' then 1 when 'blitz' then 2 when 'rapid' then 5 else 10 end;
 perform pg_advisory_xact_lock(61001);
 t:=clock_timestamp();
 if exists(select 1 from auth.users where id=u and banned_until>t) then raise exception 'Account unavailable';end if;
 if not public.chess_release70() then raise exception 'Public matchmaking is not enabled yet';end if;
 if is_rated and not coalesce((select public_enabled from chess_private.release70 where singleton),false) then raise exception 'Pilot matches are casual only';end if;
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
 join auth.users au on au.id=q.user_id and au.email_confirmed_at is not null and not au.is_anonymous and (au.banned_until is null or au.banned_until<=t)
 left join chess_private.rating70 rr on rr.user_id=q.user_id and rr.pool=mode
 where q.user_id<>u and (coalesce((select public_enabled from chess_private.release70 where singleton),false) or exists(select 1 from chess_private.pilot70 pp where pp.user_id=q.user_id)) and q.pool=mode and q.rated=is_rated and q.room_id is null and q.touched>t-interval '30 seconds'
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
end $function$;
