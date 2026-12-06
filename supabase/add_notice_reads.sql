-- 알림 읽음 표시를 서버에 남긴다 (2026-12-03)
-- 알림 목록은 기록에서 계산하므로(가족 기록 포함) 따로 저장하지 않는다.
-- 읽음은 사람마다 따로다: 엄마가 읽어도 내 알림은 안 읽음으로 남는다.
-- 같은 계정이면 어느 기기에서 봐도, 앱을 다시 깔아도 읽음이 남는다.
-- 여러 번 실행해도 안전하다. 되돌리기는 add_notice_reads_rollback.sql.

create table if not exists public.notice_reads (
  user_id   uuid not null default auth.uid() references auth.users (id) on delete cascade,
  notice_id text not null check (char_length(notice_id) <= 200),  -- 앱의 Notice.id (예: prev-<일정id>-<날짜>)
  read_at   timestamptz not null default now(),
  primary key (user_id, notice_id)
);

alter table public.notice_reads enable row level security;
grant select, insert, delete on public.notice_reads to authenticated;

drop policy if exists "notice_reads_select_own" on public.notice_reads;
create policy "notice_reads_select_own" on public.notice_reads
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists "notice_reads_insert_own" on public.notice_reads;
create policy "notice_reads_insert_own" on public.notice_reads
  for insert to authenticated with check (user_id = (select auth.uid()));

drop policy if exists "notice_reads_delete_own" on public.notice_reads;
create policy "notice_reads_delete_own" on public.notice_reads
  for delete to authenticated using (user_id = (select auth.uid()));
