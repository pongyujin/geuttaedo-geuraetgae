-- add_realtime.sql 되돌리기
do $$
declare t text;
begin
  foreach t in array array['pets', 'pet_members', 'health_records', 'hospital_visits',
                           'food_logs', 'daily_logs', 'preventions', 'daily_conditions'] loop
    if exists (select 1 from pg_publication_tables
               where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime drop table public.%I', t);
    end if;
  end loop;
end $$;
