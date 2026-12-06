-- add_family.sql 되돌리기: 2026-12-03 이전 권한(내가 만든 것만)으로 돌아간다.
-- 주의: 가족이 남긴 기록(다른 사람 user_id)이 있으면 5)의 옛 연결을 다시 걸 수 없어 건너뛴다.
--       가족 · 초대 코드 표는 지운다. 기록 자체는 지우지 않는다.

do $$
declare t text; p text;
begin
  foreach t in array array['pets', 'health_records', 'hospital_visits', 'food_logs', 'daily_logs', 'preventions', 'daily_conditions'] loop
    for p in select polname from pg_policy where polrelid = ('public.' || t)::regclass loop
      execute format('drop policy %I on public.%I', p, t);
    end loop;
    execute format('drop trigger if exists %I on public.%I', t || '_keep_author', t);
  end loop;
end $$;

create policy "Owners manage their pets" on public.pets for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Owners manage their records" on public.health_records for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "hospital_visits_own" on public.hospital_visits for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "food_logs_own" on public.food_logs for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "daily_logs_own" on public.daily_logs for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "preventions_own" on public.preventions for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "daily_conditions_own" on public.daily_conditions for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "record_photos_family_read" on storage.objects;
drop policy if exists "record_photos_family_delete" on storage.objects;

drop trigger if exists pets_add_creator on public.pets;
drop function if exists public.add_pet_creator();
drop function if exists public.keep_author();
drop function if exists public.create_pet_invite(uuid);
drop function if exists public.join_pet(text, text);
drop function if exists public.can_see_record_photo(text);
drop table if exists public.pet_invites;
drop table if exists public.pet_members;
drop function if exists public.is_pet_member(uuid);

alter table public.health_records drop constraint if exists health_records_photo_path_check;
do $$
begin
  alter table public.health_records add constraint health_records_check
    check (photo_path is null or (split_part(photo_path, '/', 1) = user_id::text and split_part(photo_path, '/', 2) = id::text));
  alter table public.health_records drop constraint if exists health_records_pet_id_fkey;
  alter table public.health_records add constraint health_records_pet_id_user_id_fkey
    foreign key (pet_id, user_id) references public.pets (id, user_id) on delete cascade;
exception when others then
  raise notice '가족이 남긴 기록이 있어 옛 연결을 건너뜀: %', sqlerrm;
end $$;

notify pgrst, 'reload schema';
