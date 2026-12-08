-- Additive indexing and verified-account hardening. No user records are modified.
set local lock_timeout='3s';
set local statement_timeout='30s';
create index if not exists arena90_user98 on chess_private.arena90(user_id);
create index if not exists blocks70_other98 on chess_private.blocks70(other_id);
create index if not exists puzzle_queue_match98 on chess_private.puzzle_queue93(match_id);
create index if not exists queue70_room98 on chess_private.queue70(room_id);
create index if not exists swiss_checkin_day_uid98 on chess_private.swiss_checkin93(day,uid);
create index if not exists swiss_checkin_uid98 on chess_private.swiss_checkin93(uid);
create index if not exists swiss_entries_uid98 on chess_private.swiss_entries93(uid);
create index if not exists swiss_pair_a98 on chess_private.swiss_pair93(a);
create index if not exists swiss_pair_b98 on chess_private.swiss_pair93(b);
create index if not exists tournament_entry_user98 on chess_private.tournament_entry91(user_id);
create index if not exists fairplay_reporter98 on public.chess_fairplay_reports(reporter);
create index if not exists friends_recipient98 on public.chess_friends(recipient);
create index if not exists match_queue_room98 on public.chess_match_queue(room_id);
create index if not exists move_audit_actor98 on public.chess_move_audit66(actor);
create index if not exists rooms_draw_offer98 on public.chess_rooms(draw_offer_by);
create index if not exists rooms_invited98 on public.chess_rooms(invited_id,created_at desc);
create index if not exists rooms_white_completed98 on public.chess_rooms(white_id,finished_at desc) where result is not null;
create index if not exists rooms_black_completed98 on public.chess_rooms(black_id,finished_at desc) where result is not null;

-- Preserve existing email verification and enrolled MFA checks, also honor active bans.
create or replace function chess_private.online_account_allowed()
returns boolean language sql stable security definer set search_path = ''
as $function$
select auth.uid() is not null
and exists (select 1 from auth.users u where u.id=auth.uid()
  and u.email_confirmed_at is not null and u.is_anonymous is false
  and (u.banned_until is null or u.banned_until<=now()))
and coalesce(auth.jwt()->>'is_anonymous','false')='false'
and (not chess_private.has_verified_factor() or auth.jwt()->>'aal'='aal2')
$function$;
