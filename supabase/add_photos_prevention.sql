-- 사진 · 예방 일정: 병원 결과지 · 영수증 사진, 먹는 것 사진, 예방 일정
-- Supabase 대시보드 → SQL Editor 에 통째로 붙여 넣고 Run 하면 된다.
-- 여러 번 실행해도 안전하다 (이미 있으면 건너뜀). 기존 테이블과 데이터는 건드리지 않는다.
-- 사진 파일은 원래 쓰던 저장소 버킷 record-photos 의 "내 아이디/" 폴더 아래에 올라간다.

-- 1) 병원 기록 · 먹는 것 기록에 붙인 사진 목록 [{id, kind, path}]
alter table public.hospital_visits
  add column if not exists photos jsonb not null default '[]'::jsonb;
alter table public.food_logs
  add column if not exists photos jsonb not null default '[]'::jsonb;

-- 2) 예방 일정 (심장사상충 약, 구충제, 접종 …)
create table if not exists public.preventions (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  pet_id      uuid not null,
  name        text not null,
  next_date   date not null,                     -- 다음 날짜 (홈 D-day, 알림)
  cycle       text not null default '매달'
              check (cycle in ('매달', '3개월마다', '6개월마다', '매년', '한 번만')),
  last_date   date,                              -- 지난번
  remind      text not null default '하루 전'
              check (remind in ('당일', '하루 전', '3일 전')),
  done        boolean not null default false,    -- '한 번만' 일정을 끝냈을 때
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists preventions_user_next_idx
  on public.preventions (user_id, next_date);

do $$
begin
  alter table public.preventions
    add constraint preventions_pet_id_fkey
    foreign key (pet_id) references public.pets (id) on delete cascade;
exception
  when duplicate_object then null;
  when others then raise notice 'preventions.pet_id 연결을 건너뜀: %', sqlerrm;
end $$;

alter table public.preventions enable row level security;

drop policy if exists "preventions_own" on public.preventions;
create policy "preventions_own" on public.preventions
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

grant select, insert, update, delete on public.preventions to authenticated;

-- 3) 사진 저장소: 내 아이디 폴더(record-photos/내아이디/…) 안에서는 올리고 보고 지울 수 있게.
--    기존 정책은 그대로 두고, 같은 범위를 허용하는 정책을 하나 더한다 (정책은 '또는'으로 합쳐진다).
drop policy if exists "record_photos_own_folder" on storage.objects;
create policy "record_photos_own_folder" on storage.objects
  for all to authenticated
  using (bucket_id = 'record-photos' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'record-photos' and (storage.foldername(name))[1] = auth.uid()::text);

-- 4) API가 바뀐 칸과 새 테이블을 바로 알아보게 한다
notify pgrst, 'reload schema';
