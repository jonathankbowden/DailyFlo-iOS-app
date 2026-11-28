-- Nov 28, 2026: several journal entries per day, each with its own time
-- stamp, plus optional symptoms (founders' decision; replaces the May 26
-- "never ask for symptoms" rule).
--
-- APPLY THIS BEFORE INSTALLING A BUILD THAT CONTAINS IT. The app now sends
-- entry_at and symptoms on every journal write; until these columns exist,
-- writes stay in the offline queue and retry (nothing is lost, but nothing
-- syncs either).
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
