-- Opt-in pseudonymous usernames; exact-match requests only, no directory.
begin;
create table if not exists chess_private.usernames98 (
 user_id uuid primary key references auth.users(id) on delete cascade,
 name text unique not null check(name ~ '^[a-z0-9_]{3,24}$')
);
create table if not exists chess_private.username_attempts98 (
 user_id uuid primary key references auth.users(id) on delete cascade,
 window_start timestamptz not null default now(), attempts int not null default 0
);
alter table chess_private.usernames98 enable row level security;
alter table chess_private.username_attempts98 enable row level security;
revoke all on chess_private.usernames98,chess_private.username_attempts98 from public,anon,authenticated;
create or replace function public.chess_set_username98(name text) returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); n text:=lower(trim(name));
begin
 if n is null or n !~ '^[a-z0-9_]{3,24}$' then raise exception 'Invalid username'; end if;
 insert into chess_private.usernames98(user_id,name) values(u,n) on conflict(user_id) do update set name=excluded.name;
exception when unique_violation then raise exception 'Username unavailable';
end $$;
create or replace function public.chess_request_username98(name text) returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=chess_private.verified_chess_user(); n text:=lower(trim(name)); other uuid; tries int;
begin
 if n is null or n !~ '^[a-z0-9_]{3,24}$' then return; end if;
 insert into chess_private.username_attempts98(user_id,window_start,attempts) values(u,now(),1)
 on conflict(user_id) do update set attempts=case when username_attempts98.window_start < now()-interval '1 hour' then 1 else least(username_attempts98.attempts+1,1000) end,
 window_start=case when username_attempts98.window_start < now()-interval '1 hour' then now() else username_attempts98.window_start end returning attempts into tries;
 if tries>10 then return; end if;
 select t.user_id into other from chess_private.usernames98 t where t.name=n;
 if other is null or other=u then return; end if;
 perform pg_advisory_xact_lock(98001);
 if exists(select 1 from chess_private.blocks70 b where (b.user_id=u and b.other_id=other) or (b.user_id=other and b.other_id=u)) then return; end if;
 if exists(select 1 from public.chess_friends f where (f.sender=u and f.recipient=other) or (f.sender=other and f.recipient=u)) then return; end if;
 if (select count(*) from public.chess_friends where sender=u or recipient=u)>=100 or (select count(*) from public.chess_friends where sender=other or recipient=other)>=100 then return;end if;
 insert into public.chess_friends(sender,recipient) values(u,other) on conflict do nothing;
end $$;
revoke all on function public.chess_set_username98(text),public.chess_request_username98(text) from public,anon,authenticated;
grant execute on function public.chess_set_username98(text),public.chess_request_username98(text) to authenticated;
commit;
