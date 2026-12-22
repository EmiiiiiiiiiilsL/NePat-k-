-- 1) Supabase → Authentication → Providers → ieslēdz "Anonymous sign-ins"
-- 2) SQL Editor → ielīmē visu un Run

create or replace function riga_now() returns timestamp
  language sql stable as $$ select now() at time zone 'Europe/Riga' $$;

create table entries (
  id text primary key,
  day date not null default (riga_now()::date),
  text text not null check (char_length(text) between 4 and 140 and text !~* '(http|www\.|@)'),
  author uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz default now(),
  unique (day, author)            -- viens ieraksts dienā katram lietotājam
);

create table votes (
  day date not null,
  uid uuid not null references auth.users(id) on delete cascade,
  entry_id text not null references entries(id) on delete cascade,
  primary key (day, uid)          -- viena balss dienā katram lietotājam
);

alter table entries enable row level security;
alter table votes enable row level security;
-- Nav UPDATE vai DELETE politiku → neviens nevar mainīt vai dzēst citu ierakstus/balsis.

create policy "lasīt ierakstus" on entries for select using (true);

create policy "iesniegt savu ierakstu 08:00–20:59 (Rīgas laiks)" on entries
  for insert to authenticated
  with check (
    author = auth.uid()
    and day = riga_now()::date
    and riga_now()::time between time '08:00' and time '20:59:59'
  );

create policy "lasīt balsis" on votes for select using (true);

create policy "balsot vienreiz 21:00–23:59 (Rīgas laiks), ne par savu ierakstu" on votes
  for insert to authenticated
  with check (
    uid = auth.uid()
    and day = riga_now()::date
    and riga_now()::time between time '21:00' and time '23:59:59'
    and not exists (select 1 from entries e where e.id = entry_id and e.author = auth.uid())
  );
