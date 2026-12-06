-- 가족 공유 실시간 반영: 가족이 기록을 남기면 앱이 바로 다시 받아온다.
-- 받는 쪽은 그 표의 읽기 권한(is_pet_member)대로만 알림을 받는다.
-- 되돌리기: add_realtime_rollback.sql
do $$
declare t text;
begin
  foreach t in array array['pets', 'pet_members', 'health_records', 'hospital_visits',
                           'food_logs', 'daily_logs', 'preventions', 'daily_conditions'] loop
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
