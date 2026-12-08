
do $check$
declare a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); rid uuid; matched uuid;
begin
 insert into auth.users(id,email,email_confirmed_at,is_anonymous) values(a,a::text||'@example.invalid',now(),false),(b,b::text||'@example.invalid',now(),false);
 update chess_private.release70 set public_enabled=true where singleton;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated','aal','aal1')::text,true);
 rid:=public.chess_room_create();
 if public.chess_search70('rapid',false) is not null then raise exception 'Unexpected room';end if;
 begin perform public.chess_search_game_66(600,false);raise exception 'Legacy queue allowed';exception when others then if sqlerrm<>'Finish or cancel public matchmaking first' then raise;end if;end;
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated','aal','aal1')::text,true);
 begin perform public.chess_room_join(rid);raise exception 'Cross queue join allowed';exception when others then if sqlerrm<>'Finish or cancel public matchmaking first' then raise;end if;end;
 matched:=public.chess_search70('rapid',false);
 if matched is null then raise exception 'Public match missing';end if;
 begin perform public.chess_room_join(rid);raise exception 'Concurrent game allowed';exception when others then if sqlerrm<>'Finish or cancel public matchmaking first' then raise;end if;end;
 perform public.chess_room_resign(matched);
 perform public.chess_cancel70();
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated','aal','aal1')::text,true);
 perform public.chess_cancel70();
 update auth.users set banned_until=now()+interval '1 hour' where id=a;
 begin perform public.chess_search70('rapid',false);raise exception 'Banned account accepted';exception when others then if sqlerrm<>'Account unavailable' then raise;end if;end;
end $check$;
