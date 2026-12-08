-- Casual online puzzle duels. No client-supplied scores or public identities.
create table if not exists chess_private.puzzle_bank93(
 id integer primary key, fen text not null, goal text not null, answer text not null
);
insert into chess_private.puzzle_bank93(id,fen,goal,answer) values
 (1,'6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1','Deliver back-rank mate on a8','a1a8'),
 (2,'4k3/8/8/6q1/8/4B3/8/4K3 w - - 0 1','Capture the queen','e3g5'),
 (3,'4k3/8/8/4q3/8/8/4RK2 w - - 0 1','Capture the queen','e1e5'),
 (4,'4k3/8/8/3q4/4P3/8/8/4K3 w - - 0 1','Capture the queen','e4d5'),
 (5,'8/4k3/8/4q3/8/5N2/8/4K3 w - - 0 1','Capture the queen','f3e5'),
 (6,'4k3/P7/8/8/8/8/8/4K3 w - - 0 1','Promote to a queen','a7a8q'),
 (7,'4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1','Capture en passant','e5d6'),
 (8,'4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1','Castle kingside','e1g1'),
 (9,'7k/6pp/8/8/8/8/8/R5K1 w - - 0 1','Deliver back-rank mate on a8','a1a8'),
 (10,'7k/5Q2/6K1/8/8/8/8/8 w - - 0 1','Deliver mate with Qg7','f7g7')
on conflict(id) do nothing;
create table if not exists chess_private.puzzle_match93(
 id uuid primary key default gen_random_uuid(), a uuid not null references auth.users(id) on delete cascade, b uuid not null references auth.users(id) on delete cascade,
 puzzles integer[] not null, starts_at timestamptz not null, ends_at timestamptz not null,
 a_index integer not null default 0,b_index integer not null default 0,a_score integer not null default 0,b_score integer not null default 0,
 a_last timestamptz,b_last timestamptz,check(a<>b)
);
create table if not exists chess_private.puzzle_queue93(
 uid uuid primary key references auth.users(id) on delete cascade,touched timestamptz not null default now(),match_id uuid references chess_private.puzzle_match93(id) on delete set null
);
alter table chess_private.puzzle_bank93 enable row level security;
alter table chess_private.puzzle_match93 enable row level security;
alter table chess_private.puzzle_queue93 enable row level security;
revoke all on chess_private.puzzle_bank93,chess_private.puzzle_match93,chess_private.puzzle_queue93 from public,anon,authenticated;
create index if not exists puzzle_match93_a on chess_private.puzzle_match93(a,ends_at desc);
create index if not exists puzzle_match93_b on chess_private.puzzle_match93(b,ends_at desc);
create index if not exists puzzle_queue93_wait on chess_private.puzzle_queue93(touched) where match_id is null;
create or replace function public.chess_puzzle_search93() returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); other uuid; rid uuid; t timestamptz; chosen_ids integer[];
begin
 perform pg_advisory_xact_lock(93003);t:=clock_timestamp();
 if not public.chess_release70() then raise exception 'Online play unavailable'; end if;
 select id into rid from chess_private.puzzle_match93 where u in(a,b) and ends_at>t and (a_index<cardinality(puzzles) or b_index<cardinality(puzzles)) order by starts_at desc limit 1;
 if rid is not null then return rid;end if;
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
begin perform pg_advisory_xact_lock(93003);delete from chess_private.puzzle_queue93 where uid=u returning match_id into rid;return rid;end $$;
create or replace function public.chess_puzzle_state93(battle uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); m chess_private.puzzle_match93%rowtype; i int; mine int; theirs int; oppindex int; p jsonb; t timestamptz:=clock_timestamp(); done boolean; total int;
begin
 select * into m from chess_private.puzzle_match93 where id=battle and u in(a,b);
 if not found then raise exception 'Battle unavailable';end if;
 i:=case when u=m.a then m.a_index else m.b_index end;mine:=case when u=m.a then m.a_score else m.b_score end;theirs:=case when u=m.a then m.b_score else m.a_score end;oppindex:=case when u=m.a then m.b_index else m.a_index end;total:=cardinality(m.puzzles);done:=t>=m.ends_at or (i>=total and oppindex>=total);
 if not done and t>=m.starts_at and i<total then select jsonb_build_object('fen',fen,'goal',goal) into p from chess_private.puzzle_bank93 where id=m.puzzles[i+1];end if;
 return jsonb_build_object('id',m.id,'server_now',t,'starts_at',m.starts_at,'ends_at',m.ends_at,'finished',done,'index',i,'total',total,'score',mine,'opponent_score',theirs,'opponent_index',oppindex,'puzzle',p);
end $$;
create or replace function public.chess_puzzle_answer93(battle uuid,expected_index integer,notation text) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); m chess_private.puzzle_match93%rowtype; i int; last_at timestamptz; answer_key text; correct boolean; t timestamptz;
begin
 select * into m from chess_private.puzzle_match93 where id=battle and u in(a,b) for update;
 if not found then raise exception 'Battle unavailable';end if;
 t:=clock_timestamp();i:=case when u=m.a then m.a_index else m.b_index end;last_at:=case when u=m.a then m.a_last else m.b_last end;
 if t<m.starts_at or t>=m.ends_at or i>=cardinality(m.puzzles) or expected_index is distinct from i then return public.chess_puzzle_state93(battle);end if;
 if last_at is not null and last_at>t-interval '300 milliseconds' then raise exception 'Please wait before the next answer';end if;
 if notation is null or notation !~ '^[a-h][1-8][a-h][1-8][qrbn]?$' then raise exception 'Invalid move notation';end if;
 select answer into answer_key from chess_private.puzzle_bank93 where id=m.puzzles[i+1];correct:=notation=answer_key;
 if u=m.a then update chess_private.puzzle_match93 set a_index=a_index+1,a_score=a_score+case when correct then 1 else 0 end,a_last=t where id=battle;
 else update chess_private.puzzle_match93 set b_index=b_index+1,b_score=b_score+case when correct then 1 else 0 end,b_last=t where id=battle;end if;
 return public.chess_puzzle_state93(battle)||jsonb_build_object('correct',correct);
end $$;
-- Extended private, unrated clock choices use the existing server-validated room creator.
create or replace function public.chess_private_clock93(seconds integer, increment_seconds integer, code text default null) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); rid uuid;
begin
 if seconds is null or seconds not in(60,180,300,600,900,1800) or increment_seconds is null or increment_seconds not between 0 and 30 then raise exception 'Invalid time control';end if;
 rid:=public.chess_room_create_timed(least(seconds,900),code,null);
 update public.chess_rooms set clock_seconds=seconds,white_ms=seconds::bigint*1000,black_ms=seconds::bigint*1000,v7_increment=increment_seconds where id=rid and white_id=u and status='waiting';
 return rid;
end $$;
revoke all on function public.chess_puzzle_search93(),public.chess_puzzle_cancel93(),public.chess_puzzle_state93(uuid),public.chess_puzzle_answer93(uuid,integer,text),public.chess_private_clock93(integer,integer,text) from public,anon,authenticated;
grant execute on function public.chess_puzzle_search93(),public.chess_puzzle_cancel93(),public.chess_puzzle_state93(uuid),public.chess_puzzle_answer93(uuid,integer,text),public.chess_private_clock93(integer,integer,text) to authenticated;