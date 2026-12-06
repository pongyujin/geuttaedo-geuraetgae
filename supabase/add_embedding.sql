ALTER TABLE public.health_records ADD COLUMN IF NOT EXISTS image_embedding jsonb;
NOTIFY pgrst, 'reload schema';
