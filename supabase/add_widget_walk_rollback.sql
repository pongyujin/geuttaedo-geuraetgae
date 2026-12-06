-- add_widget_walk.sql 되돌리기. 이 파일 다음에 add_widget.sql을 다시 실행하면 예전 widget_today가 돌아온다.
drop function if exists public.widget_add_walk(text, uuid, timestamptz, uuid);
drop function if exists public.widget_today(text, uuid, date, text);
drop function if exists public.widget_walk_minutes(uuid);
