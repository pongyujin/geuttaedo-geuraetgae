-- 홈 화면 위젯 2단계: 산책했어요 (2026-12-04)
-- add_widget.sql 다음에 실행한다. 여러 번 실행해도 안전하다. 되돌리기: add_widget_walk_rollback.sql
--
-- 1) widget_add_walk: 위젯에서 한 번 눌러 산책 기록을 남긴다.
--    시간(분)은 그 반려견의 지난 산책 시간, 없으면 30분. 기분 · 배변은 비워 둔다(앱에서 고친다).
-- 2) widget_today: 오늘 산책 목록과 '몇 분으로 기록될지'를 함께 돌려준다.
--    오늘의 기준은 기기 시간대(p_tz, 기본 Asia/Seoul).

create or replace function public.widget_walk_minutes(p_pet uuid)
returns integer language sql stable security definer set search_path = '' as $$
  select coalesce((
    select minutes from public.daily_logs
     where pet_id = p_pet and type = 'walk' and minutes > 0
     order by occurred_at desc limit 1), 30)
$$;

create or replace function public.widget_add_walk(p_token text, p_pet uuid, p_at timestamptz, p_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := public.widget_user(p_token);
begin
  if not public.widget_member(uid, p_pet) then raise exception '권한이 없어요' using errcode = '42501'; end if;
  if p_at > now() + interval '1 hour' or p_at < now() - interval '3 days' then
    raise exception '날짜가 맞지 않아요';
  end if;
  insert into public.daily_logs (id, user_id, pet_id, occurred_at, type, minutes)
    values (p_id, uid, p_pet, p_at, 'walk', public.widget_walk_minutes(p_pet))
    on conflict (id) do nothing;
end $$;

drop function if exists public.widget_today(text, uuid, date);
create or replace function public.widget_today(p_token text, p_pet uuid, p_day date, p_tz text default 'Asia/Seoul')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid := public.widget_user(p_token);
begin
  if not public.widget_member(uid, p_pet) then raise exception '권한이 없어요' using errcode = '42501'; end if;
  return jsonb_build_object(
    'family', (select count(*) from public.pet_members where pet_id = p_pet),
    'mood', (select mood from public.daily_conditions where pet_id = p_pet and day = p_day),
    'mood_by_me', (select user_id = uid from public.daily_conditions where pet_id = p_pet and day = p_day),
    'mood_by', (select m.name from public.daily_conditions c
                  join public.pet_members m on m.pet_id = c.pet_id and m.user_id = c.user_id
                 where c.pet_id = p_pet and c.day = p_day),
    'doses', coalesce((
      select jsonb_agg(jsonb_build_object(
               'visit_id', d.visit_id, 'slot', d.slot, 'given_at', d.given_at,
               'by_me', d.user_id = uid, 'by', m.name) order by d.given_at)
        from public.medication_doses d
        left join public.pet_members m on m.pet_id = d.pet_id and m.user_id = d.user_id
       where d.pet_id = p_pet and d.day = p_day), '[]'::jsonb),
    'walks', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', w.id, 'at', w.occurred_at, 'minutes', w.minutes,
               'by_me', w.user_id = uid, 'by', m.name) order by w.occurred_at)
        from public.daily_logs w
        left join public.pet_members m on m.pet_id = w.pet_id and m.user_id = w.user_id
       where w.pet_id = p_pet and w.type = 'walk'
         and (w.occurred_at at time zone p_tz)::date = p_day), '[]'::jsonb),
    'walk_minutes', public.widget_walk_minutes(p_pet)
  );
end $$;

revoke all on function public.widget_walk_minutes(uuid) from public, anon, authenticated;
revoke all on function public.widget_add_walk(text, uuid, timestamptz, uuid) from public;
revoke all on function public.widget_today(text, uuid, date, text) from public;
grant execute on function public.widget_add_walk(text, uuid, timestamptz, uuid) to anon, authenticated;
grant execute on function public.widget_today(text, uuid, date, text) to anon, authenticated;
