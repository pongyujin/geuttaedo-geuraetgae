-- add_dose_lock.sql 되돌리기: 잠금 트리거를 지우고 widget_give_dose 를 원래(void)대로.
-- widget_today 의 복용 기록 'id' 는 남겨 둬도 이전 위젯에 영향이 없다.
drop trigger if exists medication_doses_slot_lock on public.medication_doses;
drop function if exists public.medication_doses_slot_lock();

drop function if exists public.widget_give_dose(text, uuid, uuid, date, text, uuid);
create function public.widget_give_dose(p_token text, p_pet uuid, p_visit uuid, p_day date, p_slot text, p_id uuid)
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
revoke all on function public.widget_give_dose(text, uuid, uuid, date, text, uuid) from public;
grant execute on function public.widget_give_dose(text, uuid, uuid, date, text, uuid) to anon, authenticated;

drop function if exists public.widget_slot_doses(uuid, uuid, date, text);
