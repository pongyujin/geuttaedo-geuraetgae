-- add_medication.sql 되돌리기 (복용 기록이 모두 지워진다)
do $$
begin
  if exists (select 1 from pg_publication_tables
             where pubname = 'supabase_realtime' and schemaname = 'public'
               and tablename = 'medication_doses') then
    alter publication supabase_realtime drop table public.medication_doses;
  end if;
end $$;
drop table if exists public.medication_doses;
alter table public.hospital_visits drop constraint if exists hospital_visits_med_days_check;
alter table public.hospital_visits drop column if exists med_times;
alter table public.hospital_visits drop column if exists med_days;
alter table public.hospital_visits drop column if exists med_start;
alter table public.hospital_visits drop column if exists med_track;
