create table if not exists chess_private.mutual_rematch93 (
 original uuid primary key references public.chess_rooms(id) on delete cascade, white_vote timestamptz,black_vote timestamptz,new_room uuid unique references public.chess_rooms(id) on delete set null
);
alter table chess_private.mutual_rematch93 enable row level security;
revoke all on chess_private.mutual_rematch93 from public,anon,authenticated;
create or replace function public.chess_mutual_rematch93(room uuid,action text) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();r public.chess_rooms%rowtype;m chess_private.mutual_rematch93%rowtype;t timestamptz;other_id uuid;rid uuid;
begin
 if action is null or action not in('state','request','cancel') then raise exception 'Invalid rematch action';end if;
 perform pg_advisory_xact_lock(61001);t:=clock_timestamp();
 select * into r from public.chess_rooms where id=room and u in(white_id,black_id);
 if not found or r.result is null or r.v7_pool is null or r.black_id is null or r.finished_at<t-interval '10 minutes' or r.finished_at is null or exists(select 1 from chess_private.tournament_game91 g where g.room_id=room) or exists(select 1 from chess_private.swiss_pair93 g where g.room_id=room) then return jsonb_build_object('available',false);end if;
 other_id:=case when u=r.white_id then r.black_id else r.white_id end;
 if exists(select 1 from chess_private.blocks70 k where (k.user_id=u and k.other_id=other_id) or (k.user_id=other_id and k.other_id=u)) then return jsonb_build_object('available',false);end if;
 select * into m from chess_private.mutual_rematch93 where original=room;
 if m.new_room is not null then return jsonb_build_object('available',true,'room',m.new_room,'mine',true,'other',true);end if;
 if action='state' then return jsonb_build_object('available',true,'mine',coalesce(case when u=r.white_id then m.white_vote else m.black_vote end>t-interval '90 seconds',false),'other',coalesce(case when u=r.white_id then m.black_vote else m.white_vote end>t-interval '90 seconds',false));end if;
 insert into chess_private.mutual_rematch93(original) values(room) on conflict do nothing;
 if action='cancel' then
  update chess_private.mutual_rematch93 set white_vote=case when u=r.white_id then null else white_vote end,black_vote=case when u=r.black_id then null else black_vote end where original=room returning * into m;
 else
  if not public.chess_release70() then raise exception 'Online play unavailable';end if;
  if exists(select 1 from auth.users a where a.id in(r.white_id,r.black_id) and (a.banned_until>t or a.email_confirmed_at is null or a.is_anonymous)) then raise exception 'Rematch unavailable';end if;
  update chess_private.mutual_rematch93 set white_vote=case when u=r.white_id then t else white_vote end,black_vote=case when u=r.black_id then t else black_vote end where original=room returning * into m;
  if m.white_vote>t-interval '90 seconds' and m.black_vote>t-interval '90 seconds' then
   if exists(select 1 from public.chess_rooms g where g.status='playing' and g.result is null and (g.white_id in(r.white_id,r.black_id) or g.black_id in(r.white_id,r.black_id))) or exists(select 1 from chess_private.queue70 q where q.user_id in(r.white_id,r.black_id) and q.room_id is null and q.touched>t-interval '30 seconds') or exists(select 1 from public.chess_match_queue q where q.user_id in(r.white_id,r.black_id) and q.touched>t-interval '30 seconds') then raise exception 'Finish or cancel other matches first';end if;
   insert into public.chess_rooms(white_id,black_id,status,clock_seconds,white_ms,black_ms,turn_started_at,rated,v7_pool,v7_increment,v7_rated) values(r.black_id,r.white_id,'playing',r.clock_seconds,r.clock_seconds::bigint*1000,r.clock_seconds::bigint*1000,t,false,r.v7_pool,r.v7_increment,false) returning id into rid;
   update chess_private.mutual_rematch93 set new_room=rid where original=room;
  end if;
 end if;
 return jsonb_build_object('available',true,'room',rid,'mine',coalesce(case when u=r.white_id then m.white_vote else m.black_vote end>t-interval '90 seconds',false),'other',coalesce(case when u=r.white_id then m.black_vote else m.white_vote end>t-interval '90 seconds',false));
end $$;
revoke all on function public.chess_mutual_rematch93(uuid,text) from public,anon,authenticated;
grant execute on function public.chess_mutual_rematch93(uuid,text) to authenticated;