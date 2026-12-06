-- 생활 기록 테이블: 병원 · 약 기록, 오늘 컨디션
-- Supabase 대시보드 → SQL Editor 에 통째로 붙여 넣고 Run 하면 된다.
-- 여러 번 실행해도 안전하다 (이미 있으면 건너뜀). 기존 테이블과 데이터는 건드리지 않는다.

-- 1) 병원 · 약 기록
create table if not exists public.hospital_visits (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  pet_id      uuid not null,
  visited_at  timestamptz not null,
  clinic      text not null default '',
  reason      text not null default '',          -- 정기검진 / 아파서 / 접종 · 예방 / 재진
  tests       text[] not null default '{}',      -- 피검사, 엑스레이, 초음파, 소변검사, 기타
  memo        text not null default '',          -- 진단 · 처방 메모
  cost        integer not null default 0 check (cost >= 0),  -- 원. 지출에 자동 합산
  next_visit  date,                              -- 홈의 다가오는 일정(D-day)
  medicine    text not null default '',          -- 처방 약
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists hospital_visits_user_visited_idx
  on public.hospital_visits (user_id, visited_at desc);
create index if not exists hospital_visits_pet_idx
  on public.hospital_visits (pet_id);

-- 2) 오늘 컨디션 (반려견마다 하루에 하나)
create table if not exists public.daily_conditions (
  pet_id      uuid not null,
  day         date not null,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  mood        text not null check (mood in ('good', 'okay', 'bad')),
  updated_at  timestamptz not null default now(),
  primary key (pet_id, day)
);

create index if not exists daily_conditions_user_day_idx
  on public.daily_conditions (user_id, day desc);

-- 3) 반려견을 지우면 그 반려견의 기록도 함께 지워지게 연결한다.
--    pets.id 형식이 달라 연결할 수 없으면 알림만 남기고 넘어간다 (테이블은 그대로 쓸 수 있다).
do $$
begin
  alter table public.hospital_visits
    add constraint hospital_visits_pet_id_fkey
    foreign key (pet_id) references public.pets (id) on delete cascade;
exception
  when duplicate_object then null;
  when others then raise notice 'hospital_visits.pet_id 연결을 건너뜀: %', sqlerrm;
end $$;

do $$
begin
  alter table public.daily_conditions
    add constraint daily_conditions_pet_id_fkey
    foreign key (pet_id) references public.pets (id) on delete cascade;
exception
  when duplicate_object then null;
  when others then raise notice 'daily_conditions.pet_id 연결을 건너뜀: %', sqlerrm;
end $$;

-- 4) 내 기록만 보고 고칠 수 있게 (Row Level Security)
alter table public.hospital_visits enable row level security;
alter table public.daily_conditions enable row level security;

drop policy if exists "hospital_visits_own" on public.hospital_visits;
create policy "hospital_visits_own" on public.hospital_visits
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "daily_conditions_own" on public.daily_conditions;
create policy "daily_conditions_own" on public.daily_conditions
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

grant select, insert, update, delete on public.hospital_visits to authenticated;
grant select, insert, update, delete on public.daily_conditions to authenticated;

-- 5) API가 새 테이블을 바로 알아보게 한다
notify pgrst, 'reload schema';
