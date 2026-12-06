ALTER TABLE public.health_records ADD COLUMN IF NOT EXISTS observation jsonb;
NOTIFY pgrst, 'reload schema';
