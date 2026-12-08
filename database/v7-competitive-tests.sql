
do $test$
declare a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); c uuid:=gen_random_uuid(); rid uuid; r public.chess_rooms%rowtype; calc float8[]; t jsonb; blocked boolean; n int; rate_a float8;
begin
 calc:=chess_private.glicko70(1500,350,.06,1500,350,1,0);
 if abs(calc[1]-1662.31)>0.2 or abs(calc[2]-290.32)>0.3 then raise exception 'Unexpected Glicko-2 result %',calc;end if;
 if abs((chess_private.glicko70(1500,350,.06,1500,350,.5,0))[1]-1500)>0.001 then raise exception 'Draw mismatch';end if;
 if has_function_privilege('anon','public.chess_search70(text,boolean)','EXECUTE') or has_table_privilege('authenticated','chess_private.rating70','UPDATE') then raise exception 'Permissions too broad';end if;
 insert into auth.users(id,email,email_confirmed_at,is_anonymous) values(a,a::text||'@example.invalid',now(),false),(b,b::text||'@example.invalid',now(),false),(c,c::text||'@example.invalid',null,false);
 perform set_config('request.jwt.claim.sub',c::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',c,'role','authenticated','aal','aal1')::text,true);
 begin perform public.chess_search70('bullet',true);raise exception 'Unverified user accepted';exception when others then if sqlerrm='Unverified user accepted' then raise;end if;end;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated','aal','aal1')::text,true);
 if public.chess_search70('bullet',true) is not null then raise exception 'Unexpected match';end if;
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated','aal','aal1')::text,true);
 rid:=public.chess_search70('bullet',true);
 if rid is null then raise exception 'No match';end if;
 select * into r from public.chess_rooms where id=rid;
 if r.clock_seconds<>60 or r.v7_increment<>1 or not r.v7_rated or r.rated then raise exception 'Wrong room configuration';end if;
 t:=public.chess_snapshot70(rid);if t->>'server_now' is null then raise exception 'No clock timestamp';end if;
 perform set_config('request.jwt.claim.sub',c::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',c,'role','authenticated','aal','aal1')::text,true);
 begin perform public.chess_snapshot70(rid);raise exception 'Unauthorized room snapshot';exception when others then if sqlerrm='Unauthorized room snapshot' then raise;end if;end;
 update public.chess_rooms set turn_started_at=clock_timestamp()-interval '2 seconds' where id=rid;
 perform public.chess_room_move_validated(r.white_id,rid,0,'e2e4',null);
 select * into r from public.chess_rooms where id=rid;
 if r.white_ms not between 58500 and 59100 or r.black_ms<>60000 or cardinality(r.moves)<>1 then raise exception 'Incorrect increment or clock % %',r.white_ms,r.black_ms;end if;
 -- Synthetic settlement fixture: not a real played match; all data rolls back.
 update public.chess_rooms set moves=array['e2e4','e7e5','g1f3','b8c6','f1c4','g8f6','d2d3','d7d6'],result='white',finished_at=clock_timestamp() where id=rid;
 select count(*) into n from chess_private.events70 where room_id=rid;if n<>1 then raise exception 'Missing settlement';end if;
 select rating into rate_a from chess_private.rating70 where user_id=r.white_id and pool='bullet';if rate_a<1300 then raise exception 'Rating did not rise';end if;
 if exists(select 1 from public.chess_rating_events66 where room_id=rid) then raise exception 'Legacy rating double-count';end if;
 update public.chess_rooms set result='white' where id=rid;
 select count(*) into n from chess_private.events70 where room_id=rid;if n<>1 then raise exception 'Duplicate settlement';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated','aal','aal1')::text,true);
 perform public.chess_cancel70();perform public.chess_block70(rid,true);perform public.chess_report70(rid,'other');perform public.chess_report70(rid,'other');
 select count(*) into n from public.chess_fairplay_reports where room_id=rid and reporter=a;if n<>1 then raise exception 'Duplicate report';end if;
 perform public.chess_rank_opt70(true);perform public.chess_my_ratings70();perform public.chess_my_history70();perform public.chess_leaderboard70('bullet',true);update auth.users set raw_user_meta_data=jsonb_build_object('chess_skill','advanced') where id=a;perform public.chess_my_ratings70();if (select rating from chess_private.rating70 where user_id=a and pool='classical')<>1200 then raise exception 'Initial rating was reset';end if;
 perform public.chess_search70('blitz',false);
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated','aal','aal1')::text,true);
 perform public.chess_cancel70();
 if public.chess_search70('blitz',false) is not null then raise exception 'Blocked players matched';end if;
end $test$;
