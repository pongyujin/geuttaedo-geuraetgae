-- 약 복용 기록: 같은 시간 동시 기록 처리 (2026-12-04)
-- add_medication.sql, add_widget.sql, add_widget_walk.sql 다음에 실행한다.
-- 여러 번 실행해도 안전하다. 되돌리기: add_dose_lock_rollback.sql
--
-- 1) 복용 기록이 들어올 때마다 '처방 · 날짜 · 시간'별 잠금을 건다(트리거).
--    앱(새 버전 · 이전 버전 모두 테이블에 바로 저장), 위젯 함수, 오프라인 기록 올리기 모두
--    같은 insert를 거치므로 저장 경로와 상관없이 같은 잠금을 지난다.
--    이전 앱의 직접 저장을 막지 않는다: 막으면 이전 앱에 남아 있는 오프라인 기록이 영영 못 올라간다.
-- 2) widget_give_dose 는 저장한 뒤 그 시간의 복용 기록 전부를 돌려준다.
--    잠금 덕분에 두 가족이 동시에 눌러도 나중 사람은 먼저 사람의 기록을 반드시 본다.
--    이미 기록이 있어도 저장한다(실제로 두 번 먹였다면 그것도 건강 기록이다). 지우지 않는다.

create or replace function public.medication_doses_slot_lock()
returns trigger language plpgsql set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(
    hashtextextended(new.visit_id::text || '|' || new.day::text || '|' || new.slot, 0));
  return new;
end $$;

drop trigger if exists medication_doses_slot_lock on public.medication_doses;
create trigger medication_doses_slot_lock before insert on public.medication_doses
  for each row execute function public.medication_doses_slot_lock();

-- 그 시간의 복용 기록 (먼저 남긴 것부터)
create or replace function public.widget_slot_doses(p_user uuid, p_visit uuid, p_day date, p_slot text)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', d.id, 'visit_id', d.visit_id, 'slot', d.slot, 'given_at', d.given_at,
           'by_me', d.user_id = p_user, 'by', m.name) order by d.given_at, d.created_at), '[]'::jsonb)
    from public.medication_doses d
    left join public.pet_members m on m.pet_id = d.pet_id and m.user_id = d.user_id
   where d.visit_id = p_visit and d.day = p_day and d.slot = p_slot
$$;

-- 약 먹였어요: 저장하고, 그 시간의 기록 전부를 돌려준다 (돌려주는 값이 void → jsonb 로 바뀐다)
drop function if exists public.widget_give_dose(text, uuid, uuid, date, text, uuid);
create function public.widget_give_dose(p_token text, p_pet uuid, p_visit uuid, p_day date, p_slot text, p_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid := public.widget_user(p_token);
begin
  if not public.widget_member(uid, p_pet) then raise exception '권한이 없어요' using errcode = '42501'; end if;
  if not exists (select 1 from public.hospital_visits v where v.id = p_visit and v.pet_id = p_pet and v.med_track) then
    raise exception '처방 기록이 없어요';
  end if;
  -- 같은 id(오프라인 기록을 다시 올림)는 한 번만 들어간다. 잠금은 트리거가 건다.
  insert into public.medication_doses (id, user_id, pet_id, visit_id, day, slot, given_at)
    values (p_id, uid, p_pet, p_visit, p_day, p_slot, now())
    on conflict (id) do nothing;
  return jsonb_build_object('doses', public.widget_slot_doses(uid, p_visit, p_day, p_slot));
end $$;

-- 오늘 상태: 복용 기록에 id 를 더한다 (위젯이 '복용 기록 2건'을 정확히 센다)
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
               'id', d.id, 'visit_id', d.visit_id, 'slot', d.slot, 'given_at', d.given_at,
               'by_me', d.user_id = uid, 'by', m.name) order by d.given_at, d.created_at)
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

revoke all on function public.medication_doses_slot_lock() from public, anon, authenticated;
revoke all on function public.widget_slot_doses(uuid, uuid, date, text) from public, anon, authenticated;
revoke all on function public.widget_give_dose(text, uuid, uuid, date, text, uuid) from public;
revoke all on function public.widget_today(text, uuid, date, text) from public;
grant execute on function public.widget_give_dose(text, uuid, uuid, date, text, uuid) to anon, authenticated;
grant execute on function public.widget_today(text, uuid, date, text) to anon, authenticated;
