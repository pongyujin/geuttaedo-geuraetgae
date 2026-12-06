-- 가족 공유: 한 반려견의 기록을 가족이 함께 보고 남긴다 (2026-12-03)
-- 초대 코드(8자리, 3일 유효)로 가족이 된다. 가족은 모두 똑같은 권한이다:
-- 기록 보기 · 남기기 · 고치기 · 지우기, 반려견 정보 고치기, 가족 초대 · 내보내기.
-- 기록의 user_id는 '처음 남긴 사람'으로 남는다 (누가 기록했는지 보여주는 데 쓴다).
-- 여러 번 실행해도 안전하다. 되돌리기는 add_family_rollback.sql.

-- 1) 반려견 가족 · 초대 코드
create table if not exists public.pet_members (
  pet_id    uuid not null references public.pets (id) on delete cascade,
  user_id   uuid not null references auth.users (id) on delete cascade,
  name      text not null default '' check (char_length(name) <= 12),  -- 가족 안에서 보일 이름 (엄마, 아빠 …)
  joined_at timestamptz not null default now(),
  primary key (pet_id, user_id)
);
create index if not exists pet_members_user_idx on public.pet_members (user_id);

-- 지금까지 등록한 반려견은 등록한 사람이 첫 가족
insert into public.pet_members (pet_id, user_id)
select id, user_id from public.pets
on conflict do nothing;

create table if not exists public.pet_invites (
  code       text primary key,
  pet_id     uuid not null references public.pets (id) on delete cascade,
  created_by uuid not null default auth.uid() references auth.users (id) on delete cascade,
  expires_at timestamptz not null default now() + interval '3 days'
);
alter table public.pet_invites enable row level security;  -- 정책 없음: 아래 함수로만 쓴다

-- 2) 확인 함수 (정책 안에서 쓰므로 security definer)
create or replace function public.is_pet_member(p_pet uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.pet_members m
    where m.pet_id = p_pet and m.user_id = auth.uid()
  );
$$;

-- 3) 반려견을 새로 등록하면 등록한 사람이 가족이 된다
create or replace function public.add_pet_creator()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.pet_members (pet_id, user_id) values (new.id, new.user_id)
  on conflict do nothing;
  return new;
end $$;
drop trigger if exists pets_add_creator on public.pets;
create trigger pets_add_creator after insert on public.pets
  for each row execute function public.add_pet_creator();

-- 4) 가족이 고쳐도 '처음 남긴 사람'은 바뀌지 않는다
create or replace function public.keep_author()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.user_id := old.user_id;
  return new;
end $$;
do $$
declare t text;
begin
  foreach t in array array['pets', 'health_records', 'hospital_visits', 'food_logs', 'daily_logs', 'preventions'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_keep_author', t);
    execute format('create trigger %I before update on public.%I for each row execute function public.keep_author()', t || '_keep_author', t);
  end loop;
end $$;

-- 5) 구토 기록: 반려견과 '등록한 사람'을 같이 묶던 연결을 반려견만으로 바꾼다
alter table public.health_records drop constraint if exists health_records_pet_id_user_id_fkey;
do $$
begin
  alter table public.health_records
    add constraint health_records_pet_id_fkey
    foreign key (pet_id) references public.pets (id) on delete cascade;
exception when duplicate_object then null;
end $$;
-- 사진 경로: 올린 사람 폴더/기록 id/… (가족이 사진을 바꾸면 가족 폴더에 올라간다)
alter table public.health_records drop constraint if exists health_records_check;
alter table public.health_records drop constraint if exists health_records_photo_path_check;
alter table public.health_records add constraint health_records_photo_path_check
  check (photo_path is null or split_part(photo_path, '/', 2) = id::text);

-- 6) 권한: '내가 만든 것'에서 '내가 가족인 반려견의 것'으로
drop policy if exists "Owners manage their pets" on public.pets;
drop policy if exists "pets_family_select" on public.pets;
drop policy if exists "pets_family_insert" on public.pets;
drop policy if exists "pets_family_update" on public.pets;
drop policy if exists "pets_family_delete" on public.pets;
create policy "pets_family_select" on public.pets for select to authenticated
  using (user_id = (select auth.uid()) or public.is_pet_member(id));
create policy "pets_family_insert" on public.pets for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "pets_family_update" on public.pets for update to authenticated
  using (public.is_pet_member(id)) with check (public.is_pet_member(id));
create policy "pets_family_delete" on public.pets for delete to authenticated
  using (public.is_pet_member(id));

do $$
declare
  t text;
  old_policy text;
begin
  foreach t in array array['health_records', 'hospital_visits', 'food_logs', 'daily_logs', 'preventions', 'daily_conditions'] loop
    for old_policy in select polname from pg_policy where polrelid = ('public.' || t)::regclass loop
      execute format('drop policy %I on public.%I', old_policy, t);
    end loop;
    execute format('create policy %I on public.%I for select to authenticated using (public.is_pet_member(pet_id))', t || '_family_select', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.is_pet_member(pet_id) and user_id = (select auth.uid()))', t || '_family_insert', t);
    execute format('create policy %I on public.%I for delete to authenticated using (public.is_pet_member(pet_id))', t || '_family_delete', t);
    if t = 'daily_conditions' then
      -- 오늘 컨디션은 반려견마다 하루 하나: 마지막으로 남긴 사람이 적힌다
      execute format('create policy %I on public.%I for update to authenticated using (public.is_pet_member(pet_id)) with check (public.is_pet_member(pet_id) and user_id = (select auth.uid()))', t || '_family_update', t);
    else
      execute format('create policy %I on public.%I for update to authenticated using (public.is_pet_member(pet_id)) with check (public.is_pet_member(pet_id))', t || '_family_update', t);
    end if;
  end loop;
end $$;

alter table public.pet_members enable row level security;
drop policy if exists "pet_members_select" on public.pet_members;
drop policy if exists "pet_members_update_own_name" on public.pet_members;
drop policy if exists "pet_members_delete" on public.pet_members;
create policy "pet_members_select" on public.pet_members for select to authenticated
  using (public.is_pet_member(pet_id));
create policy "pet_members_update_own_name" on public.pet_members for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "pet_members_delete" on public.pet_members for delete to authenticated
  using (public.is_pet_member(pet_id));
grant select, update, delete on public.pet_members to authenticated;

-- 7) 사진: 내 폴더는 그대로. 가족 폴더의 사진은 '내가 가족인 반려견의 기록' 사진만 보고 지울 수 있다.
--    경로: 올린 사람/기록 id/… · 올린 사람/visit-병원기록 id/… · 올린 사람/food-먹는것 id/…
create or replace function public.can_see_record_photo(p_name text)
returns boolean language plpgsql stable security definer set search_path = '' as $$
declare
  folder text := split_part(p_name, '/', 2);
  rid uuid;
  pet uuid;
begin
  begin
    rid := regexp_replace(folder, '^(visit|food)-', '')::uuid;
  exception when others then
    return false;
  end;
  if folder like 'visit-%' then
    select pet_id into pet from public.hospital_visits where id = rid;
  elsif folder like 'food-%' then
    select pet_id into pet from public.food_logs where id = rid;
  else
    select pet_id into pet from public.health_records where id = rid;
  end if;
  return pet is not null and public.is_pet_member(pet);
end $$;
drop policy if exists "record_photos_family_read" on storage.objects;
drop policy if exists "record_photos_family_delete" on storage.objects;
create policy "record_photos_family_read" on storage.objects for select to authenticated
  using (bucket_id = 'record-photos' and public.can_see_record_photo(name));
create policy "record_photos_family_delete" on storage.objects for delete to authenticated
  using (bucket_id = 'record-photos' and public.can_see_record_photo(name));

-- 8) 초대 코드 만들기 · 코드로 가족 되기
create or replace function public.create_pet_invite(p_pet uuid)
returns text language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';  -- 헷갈리는 0 O 1 I 뺌, 32자
  bytes bytea;
  code text;
  i int;
begin
  if auth.uid() is null or not public.is_pet_member(p_pet) then
    raise exception '이 반려견의 가족만 초대할 수 있어요.' using errcode = '42501';
  end if;
  delete from public.pet_invites where expires_at < now();
  loop
    bytes := uuid_send(gen_random_uuid());
    code := '';
    foreach i in array array[0, 1, 2, 3, 4, 5, 10, 11] loop  -- uuid v4의 무작위 바이트만
      code := code || substr(alphabet, get_byte(bytes, i) % 32 + 1, 1);
    end loop;
    begin
      insert into public.pet_invites (code, pet_id, created_by) values (code, p_pet, auth.uid());
      return code;
    exception when unique_violation then
      -- 같은 코드가 있으면 다시 만든다
    end;
  end loop;
end $$;

create or replace function public.join_pet(p_code text, p_name text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_pet uuid;
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  v_name text := left(btrim(coalesce(p_name, '')), 12);
begin
  if auth.uid() is null then
    raise exception '로그인이 필요해요.' using errcode = '42501';
  end if;
  select pet_id into v_pet from public.pet_invites
  where code = v_code and expires_at > now();
  if v_pet is null then
    raise exception '초대 코드가 맞지 않거나 기간이 지났어요.' using errcode = 'P0002';
  end if;
  insert into public.pet_members (pet_id, user_id, name) values (v_pet, auth.uid(), v_name)
  on conflict (pet_id, user_id) do update
    set name = coalesce(nullif(excluded.name, ''), public.pet_members.name);
  return v_pet;
end $$;

-- 트리거 함수는 직접 부를 일이 없다
revoke all on function public.add_pet_creator() from public, anon, authenticated;
revoke all on function public.keep_author() from public, anon, authenticated;
revoke all on function public.create_pet_invite(uuid) from public, anon;
revoke all on function public.join_pet(text, text) from public, anon;
revoke all on function public.is_pet_member(uuid) from public, anon;
revoke all on function public.can_see_record_photo(text) from public, anon;
grant execute on function public.create_pet_invite(uuid) to authenticated;
grant execute on function public.join_pet(text, text) to authenticated;
grant execute on function public.is_pet_member(uuid) to authenticated;
grant execute on function public.can_see_record_photo(text) to authenticated;

notify pgrst, 'reload schema';
