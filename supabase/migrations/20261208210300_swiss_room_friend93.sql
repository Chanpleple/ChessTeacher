create or replace function public.chess_swiss_room93(room uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();d jsonb;
begin select jsonb_build_object('day',p.day,'round',p.round_no) into d from chess_private.swiss_pair93 p where p.room_id=room and u in(p.a,p.b);return d;end $$;
revoke all on function public.chess_swiss_room93(uuid) from public,anon,authenticated;
grant execute on function public.chess_swiss_room93(uuid) to authenticated;
create or replace function public.chess_private_friend93(seconds integer,increment_seconds integer,friend uuid) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user();rid uuid;
begin
 if seconds is null or seconds not in(60,180,300,600,900,1800) or increment_seconds is null or increment_seconds not between 0 and 30 or friend is null then raise exception 'Invalid time control or friend';end if;
 rid:=public.chess_room_create_timed(least(seconds,900),null,friend);
 update public.chess_rooms set clock_seconds=seconds,white_ms=seconds::bigint*1000,black_ms=seconds::bigint*1000,v7_increment=increment_seconds where id=rid and white_id=u and status='waiting';
 return rid;
end $$;
revoke all on function public.chess_private_friend93(integer,integer,uuid) from public,anon,authenticated;
grant execute on function public.chess_private_friend93(integer,integer,uuid) to authenticated;