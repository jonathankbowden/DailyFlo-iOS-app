-- Nov 28, 2026: three journal changes from the founders.
--   1. Several entries per day, each with its own time stamp (entry_at).
--   2. Optional symptoms on an entry (replaces the May 26 "never ask for
--      symptoms" rule).
--   3. A new list of nine feelings: joy, love, grief, fear, anger, shame,
--      hope, gratitude, guilt.
--
-- APPLY THIS BEFORE INSTALLING A BUILD THAT CONTAINS IT. The app now sends
-- entry_at and symptoms on every journal write and can send the new feelings.
-- Until this has run, those writes are rejected, stay in the app's offline
-- queue and retry (nothing is lost, but nothing syncs either).
--
-- Re-runnable. No new table, so no new grants are needed, and
-- delete_my_account() already deletes emotion_entries rows.

alter table public.emotion_entries
  add column if not exists entry_at timestamptz,
  add column if not exists symptoms text[] not null default '{}';

-- Older rows keep entry_at null: the app falls back to entry_date plus the
-- local time of created_at, which is what it showed before.

comment on column public.emotion_entries.entry_at is
  'Exact time the entry was saved. entry_date stays the calendar day; a day can hold several entries.';
comment on column public.emotion_entries.symptoms is
  'Checked symptom labels from SymptomCatalog.swift. Plain text so the list can change.';

-- Feelings. The four older words (glad, sad, hurt, lonely) stay valid so
-- existing rows keep the feeling they were saved with; the app no longer
-- offers them. anger, fear, shame and guilt are unchanged.
alter table public.emotion_entries
  drop constraint if exists emotion_entries_primary_emotion_check;
alter table public.emotion_entries
  add constraint emotion_entries_primary_emotion_check
  check (primary_emotion = any (array[
    'joy', 'love', 'grief', 'fear', 'anger', 'shame', 'hope', 'gratitude', 'guilt',
    'glad', 'sad', 'hurt', 'lonely'
  ]));
