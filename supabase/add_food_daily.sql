-- 생활 기록 테이블 2: 먹는 것, 일상(산책 · 체중 · 미용)
-- Supabase 대시보드 → SQL Editor 에 통째로 붙여 넣고 Run 하면 된다.
-- 여러 번 실행해도 안전하다 (이미 있으면 건너뜀). 기존 테이블과 데이터는 건드리지 않는다.

-- 1) 먹는 것: 사료 바꿈 / 새 간식 / 기타
create table if not exists public.food_logs (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  pet_id       uuid not null,
  occurred_at  timestamptz not null,
  type         text not null check (type in ('feed', 'snack', 'other')),
  from_food    text not null default '',   -- 사료 바꿈: 원래 사료
  to_food      text not null default '',   -- 사료 바꿈: 새 사료
  way          text not null default '',   -- 한 번에 / 섞어서 천천히 / 잘 모름
  snack        text not null default '',   -- 새 간식: 이름
  amount       text not null default '',   -- 한 입 / 조금 / 많이
  what         text not null default '',   -- 기타: 무엇을 먹었는지
  watch        boolean not null default false,  -- 3일 동안 지켜보기
  memo         text not null default '',
  cost         integer not null default 0 check (cost >= 0),  -- 원. 지출에 자동 합산
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create index if not exists food_logs_user_occurred_idx
  on public.food_logs (user_id, occurred_at desc);
create index if not exists food_logs_pet_idx on public.food_logs (pet_id);

-- 2) 일상: 산책 / 체중 / 미용 / 기타
create table if not exists public.daily_logs (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  pet_id       uuid not null,
  occurred_at  timestamptz not null,
  type         text not null check (type in ('walk', 'weight', 'groom', 'other')),
  minutes      integer check (minutes is null or minutes >= 0),      -- 산책: 걸은 시간(분)
  walk_mood    text not null default '',       -- 산책: 신나게 / 보통 / 힘들어함
  potty        text[] not null default '{}',   -- 산책: 소변, 대변, 없음
  weight_kg    numeric(5, 2) check (weight_kg is null or weight_kg > 0),  -- 체중
  place        text not null default '',       -- 체중: 집에서 / 병원에서
  groom_items  text[] not null default '{}',   -- 미용: 목욕, 털 깎기, 발톱, 귀 청소
  groom_where  text not null default '',       -- 미용: 미용실 / 집에서
  cost         integer not null default 0 check (cost >= 0),  -- 원. 지출에 자동 합산
  title        text not null default '',       -- 기타: 무엇을 했는지
  memo         text not null default '',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create index if not exists daily_logs_user_occurred_idx
  on public.daily_logs (user_id, occurred_at desc);
create index if not exists daily_logs_pet_idx on public.daily_logs (pet_id);

-- 3) 반려견을 지우면 그 반려견의 기록도 함께 지워지게 연결한다.
--    연결할 수 없으면 알림만 남기고 넘어간다 (테이블은 그대로 쓸 수 있다).
do $$
begin
  alter table public.food_logs
    add constraint food_logs_pet_id_fkey
    foreign key (pet_id) references public.pets (id) on delete cascade;
exception
  when duplicate_object then null;
  when others then raise notice 'food_logs.pet_id 연결을 건너뜀: %', sqlerrm;
end $$;

do $$
begin
  alter table public.daily_logs
    add constraint daily_logs_pet_id_fkey
    foreign key (pet_id) references public.pets (id) on delete cascade;
exception
  when duplicate_object then null;
  when others then raise notice 'daily_logs.pet_id 연결을 건너뜀: %', sqlerrm;
end $$;

-- 4) 내 기록만 보고 고칠 수 있게 (Row Level Security)
alter table public.food_logs enable row level security;
alter table public.daily_logs enable row level security;

drop policy if exists "food_logs_own" on public.food_logs;
create policy "food_logs_own" on public.food_logs
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "daily_logs_own" on public.daily_logs;
create policy "daily_logs_own" on public.daily_logs
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

grant select, insert, update, delete on public.food_logs to authenticated;
grant select, insert, update, delete on public.daily_logs to authenticated;

-- 5) API가 새 테이블을 바로 알아보게 한다
notify pgrst, 'reload schema';
