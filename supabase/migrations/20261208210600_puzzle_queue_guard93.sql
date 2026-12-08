create or replace function public.chess_puzzle_search93() returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); other uuid; rid uuid; t timestamptz; chosen_ids integer[];
begin
 perform pg_advisory_xact_lock(93003);t:=clock_timestamp();
 if not public.chess_release70() or exists(select 1 from auth.users where id=u and banned_until>t) then raise exception 'Online play unavailable';end if;
 select id into rid from chess_private.puzzle_match93 where u in(a,b) and ends_at>t and (a_index<cardinality(puzzles) or b_index<cardinality(puzzles)) order by starts_at desc limit 1;
 if rid is not null then return rid;end if;
 if exists(select 1 from chess_private.puzzle_queue93 where uid=u and touched>t-interval '700 milliseconds') then return null;end if;
 delete from chess_private.puzzle_queue93 where touched<t-interval '30 seconds';
 insert into chess_private.puzzle_queue93(uid,touched) values(u,t) on conflict(uid) do update set touched=excluded.touched,match_id=null;
 select q.uid into other from chess_private.puzzle_queue93 q join auth.users au on au.id=q.uid
 where q.uid<>u and q.match_id is null and q.touched>t-interval '20 seconds' and au.email_confirmed_at is not null and not au.is_anonymous and (au.banned_until is null or au.banned_until<=t)
 and not exists(select 1 from chess_private.blocks70 k where (k.user_id=u and k.other_id=q.uid) or (k.user_id=q.uid and k.other_id=u))
 and not exists(select 1 from chess_private.puzzle_match93 m where q.uid in(m.a,m.b) and m.ends_at>t and (m.a_index<cardinality(m.puzzles) or m.b_index<cardinality(m.puzzles)))
 order by q.touched limit 1;
 if other is null then return null;end if;
 select array_agg(id order by ord) into chosen_ids from (select id,random() ord from chess_private.puzzle_bank93 order by ord limit 10) s;
 if cardinality(chosen_ids)<5 then raise exception 'Puzzle bank unavailable';end if;
 insert into chess_private.puzzle_match93(a,b,puzzles,starts_at,ends_at) values(u,other,chosen_ids,t+interval '5 seconds',t+interval '95 seconds') returning id into rid;
 update chess_private.puzzle_queue93 set match_id=rid,touched=t where uid in(u,other);
 return rid;
end $$;
create or replace function public.chess_puzzle_cancel93() returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); rid uuid;
begin perform pg_advisory_xact_lock(93003);delete from chess_private.puzzle_queue93 where uid=u returning match_id into rid;if rid is not null and exists(select 1 from chess_private.puzzle_match93 m where m.id=rid and m.ends_at>clock_timestamp() and (m.a_index<cardinality(m.puzzles) or m.b_index<cardinality(m.puzzles))) then return rid;end if;return null;end $$;
