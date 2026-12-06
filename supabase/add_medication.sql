-- 약 복용 관리 (2026-12-03)
-- 처방 일정은 병원 기록(hospital_visits)에 함께 둔다: 같은 정보를 두 번 입력하지 않게.
-- 복용 기록은 medication_doses 에 한 번 먹일 때마다 한 줄. 가족 모두 보고 남긴다(is_pet_member).
-- 같은 시간에 두 사람이 남긴 기록도 지우지 않고 둘 다 남긴다(앱이 '두 번 기록됨'으로 보여준다).
-- 여러 번 실행해도 안전하다. 되돌리기: add_medication_rollback.sql

-- 1) 병원 기록에 복용 관리 칸
alter table public.hospital_visits add column if not exists med_track boolean not null default false;
alter table public.hospital_visits add column if not exists med_start date;
alter table public.hospital_visits add column if not exists med_days integer;
alter table public.hospital_visits add column if not exists med_times text[] not null default '{}';
do $$
begin
  alter table public.hospital_visits
    add constraint hospital_visits_med_days_check check (med_days is null or med_days between 1 and 365);
exception when duplicate_object then null;
end $$;

-- 2) 복용 기록
create table if not exists public.medication_doses (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  pet_id      uuid not null references public.pets (id) on delete cascade,
  visit_id    uuid not null references public.hospital_visits (id) on delete cascade,
  day         date not null,                                   -- 먹일 날
  slot        text not null check (slot ~ '^[0-2][0-9]:[0-5][0-9]$'),  -- 처방 시간 '08:00'
  given_at    timestamptz not null,                            -- 실제로 먹였다고 누른 때
  created_at  timestamptz not null default now()
);
create index if not exists medication_doses_visit_idx on public.medication_doses (visit_id, day);
create index if not exists medication_doses_pet_idx on public.medication_doses (pet_id, day desc);

-- 3) 권한: 내가 가족인 반려견의 것. 남길 때는 내 이름으로만.
alter table public.medication_doses enable row level security;
drop policy if exists "medication_doses_family_select" on public.medication_doses;
drop policy if exists "medication_doses_family_insert" on public.medication_doses;
drop policy if exists "medication_doses_family_update" on public.medication_doses;
drop policy if exists "medication_doses_family_delete" on public.medication_doses;
create policy "medication_doses_family_select" on public.medication_doses for select to authenticated
  using (public.is_pet_member(pet_id));
create policy "medication_doses_family_insert" on public.medication_doses for insert to authenticated
  with check (public.is_pet_member(pet_id) and user_id = (select auth.uid()));
create policy "medication_doses_family_update" on public.medication_doses for update to authenticated
  using (public.is_pet_member(pet_id)) with check (public.is_pet_member(pet_id));
create policy "medication_doses_family_delete" on public.medication_doses for delete to authenticated
  using (public.is_pet_member(pet_id));
grant select, insert, update, delete on public.medication_doses to authenticated;

-- 고쳐도 먹인 사람은 그대로
drop trigger if exists medication_doses_keep_author on public.medication_doses;
create trigger medication_doses_keep_author before update on public.medication_doses
  for each row execute function public.keep_author();

-- 4) 실시간 반영: 가족이 먹이면 다른 기기 홈이 바로 바뀐다
do $$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and schemaname = 'public'
                   and tablename = 'medication_doses') then
    alter publication supabase_realtime add table public.medication_doses;
  end if;
end $$;
