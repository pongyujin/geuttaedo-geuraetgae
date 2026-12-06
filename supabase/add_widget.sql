-- 홈 화면 위젯 (2026-12-04)
-- 위젯은 앱의 로그인 토큰을 쓰지 않는다(앱과 위젯이 같은 토큰을 갱신하다 부딪치면 로그아웃될 수 있다).
-- 대신 기기마다 '위젯 열쇠'(무작위 32바이트)를 만들어 서버에는 해시만 둔다.
-- 위젯은 공개 키 + 위젯 열쇠로 아래 함수만 부를 수 있다: 오늘 상태 읽기, 컨디션 저장, 약 먹였어요.
-- 모든 함수는 열쇠의 주인이 그 반려견의 가족인지 확인한다.
-- 여러 번 실행해도 안전하다. 되돌리기: add_widget_rollback.sql

create table if not exists public.widget_tokens (
  token_hash   text primary key,                     -- sha256(열쇠) 16진수
  user_id      uuid not null references auth.users (id) on delete cascade,
  created_at   timestamptz not null default now(),
  last_used_at timestamptz
);
alter table public.widget_tokens enable row level security;  -- 정책 없음: 아래 함수로만 다룬다
revoke all on public.widget_tokens from anon, authenticated;

create or replace function public.widget_hash(p_token text)
returns text language sql immutable set search_path = '' as $$
  select encode(sha256(convert_to(p_token, 'UTF8')), 'hex')
$$;

-- 열쇠의 주인 (없거나 너무 짧으면 null)
create or replace function public.widget_user(p_token text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare uid uuid;
begin
  if p_token is null or char_length(p_token) < 32 then return null; end if;
  update public.widget_tokens set last_used_at = now()
    where token_hash = public.widget_hash(p_token)
    returning user_id into uid;
  return uid;
end $$;

create or replace function public.widget_member(p_user uuid, p_pet uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select p_user is not null and exists (
    select 1 from public.pet_members m where m.pet_id = p_pet and m.user_id = p_user)
$$;

-- 앱(로그인한 사람)이 이 기기의 위젯 열쇠를 등록한다
create or replace function public.widget_register(p_token text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception '로그인이 필요해요'; end if;
  if p_token is null or char_length(p_token) < 32 then raise exception '열쇠가 짧아요'; end if;
  insert into public.widget_tokens (token_hash, user_id)
    values (public.widget_hash(p_token), auth.uid())
    on conflict (token_hash) do update set user_id = excluded.user_id, created_at = now();
end $$;

-- 로그아웃하면 지운다 (열쇠를 가진 쪽만 지울 수 있다)
create or replace function public.widget_revoke(p_token text)
returns void language sql security definer set search_path = '' as $$
  delete from public.widget_tokens where token_hash = public.widget_hash(p_token)
$$;

-- 오늘 상태: 컨디션(남긴 사람), 약 복용 기록, 가족 수
create or replace function public.widget_today(p_token text, p_pet uuid, p_day date)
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
       where d.pet_id = p_pet and d.day = p_day), '[]'::jsonb)
  );
end $$;

-- 컨디션 저장 (반려견마다 하루 하나, 마지막에 남긴 사람)
create or replace function public.widget_set_mood(p_token text, p_pet uuid, p_day date, p_mood text)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := public.widget_user(p_token);
begin
  if not public.widget_member(uid, p_pet) then raise exception '권한이 없어요' using errcode = '42501'; end if;
  if p_day > current_date + 1 or p_day < current_date - 2 then raise exception '날짜가 맞지 않아요'; end if;
  insert into public.daily_conditions (pet_id, day, user_id, mood, updated_at)
    values (p_pet, p_day, uid, p_mood, now())
    on conflict (pet_id, day) do update
      set mood = excluded.mood, user_id = excluded.user_id, updated_at = now();
end $$;

-- 약 먹였어요 (그 반려견의 처방 기록에만)
create or replace function public.widget_give_dose(p_token text, p_pet uuid, p_visit uuid, p_day date, p_slot text, p_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := public.widget_user(p_token);
begin
  if not public.widget_member(uid, p_pet) then raise exception '권한이 없어요' using errcode = '42501'; end if;
  if not exists (select 1 from public.hospital_visits v where v.id = p_visit and v.pet_id = p_pet and v.med_track) then
    raise exception '처방 기록이 없어요';
  end if;
  insert into public.medication_doses (id, user_id, pet_id, visit_id, day, slot, given_at)
    values (p_id, uid, p_pet, p_visit, p_day, p_slot, now())
    on conflict (id) do nothing;
end $$;

revoke all on function public.widget_hash(text) from public;
revoke all on function public.widget_user(text) from public, anon, authenticated;
revoke all on function public.widget_member(uuid, uuid) from public, anon, authenticated;
revoke all on function public.widget_register(text) from public, anon;
revoke all on function public.widget_revoke(text) from public;
revoke all on function public.widget_today(text, uuid, date) from public;
revoke all on function public.widget_set_mood(text, uuid, date, text) from public;
revoke all on function public.widget_give_dose(text, uuid, uuid, date, text, uuid) from public;
grant execute on function public.widget_register(text) to authenticated;
grant execute on function public.widget_revoke(text) to anon, authenticated;
grant execute on function public.widget_today(text, uuid, date) to anon, authenticated;
grant execute on function public.widget_set_mood(text, uuid, date, text) to anon, authenticated;
grant execute on function public.widget_give_dose(text, uuid, uuid, date, text, uuid) to anon, authenticated;
