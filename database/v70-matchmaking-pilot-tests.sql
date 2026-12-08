
do $pilot$
declare a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); c uuid:=gen_random_uuid(); rid uuid;
begin
 update chess_private.release70 set public_enabled=false where singleton;
 insert into auth.users(id,email,email_confirmed_at,is_anonymous) values(a,a::text||'@example.invalid',now(),false),(b,b::text||'@example.invalid',now(),false),(c,c::text||'@example.invalid',now(),false);
 insert into chess_private.pilot70 values(a),(b);
 if has_table_privilege('authenticated','chess_private.pilot70','INSERT') then raise exception 'Pilot enrollment exposed';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated','aal','aal1')::text,true);
 if not public.chess_release70() then raise exception 'Pilot unavailable';end if;
 begin perform public.chess_search70('blitz',true);raise exception 'Rated pilot accepted';exception when others then if sqlerrm<>'Pilot matches are casual only' then raise;end if;end;
 if public.chess_search70('blitz',false) is not null then raise exception 'Unexpected match';end if;
 perform set_config('request.jwt.claim.sub',c::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',c,'role','authenticated','aal','aal1')::text,true);
 if public.chess_release70() then raise exception 'Unenrolled account admitted';end if;
 begin perform public.chess_search70('blitz',false);raise exception 'Unenrolled search accepted';exception when others then if sqlerrm<>'Public matchmaking is not enabled yet' then raise;end if;end;
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated','aal','aal1')::text,true);
 rid:=public.chess_search70('blitz',false);
 if rid is null then raise exception 'Pilot match missing';end if;
 if not exists(select 1 from public.chess_rooms where id=rid and a in(white_id,black_id) and b in(white_id,black_id) and not v7_rated) then raise exception 'Incorrect pilot room';end if;
end $pilot$;