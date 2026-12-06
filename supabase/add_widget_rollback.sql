-- add_widget.sql 되돌리기
drop function if exists public.widget_give_dose(text, uuid, uuid, date, text, uuid);
drop function if exists public.widget_set_mood(text, uuid, date, text);
drop function if exists public.widget_today(text, uuid, date);
drop function if exists public.widget_revoke(text);
drop function if exists public.widget_register(text);
drop function if exists public.widget_member(uuid, uuid);
drop function if exists public.widget_user(text);
drop function if exists public.widget_hash(text);
drop table if exists public.widget_tokens;
