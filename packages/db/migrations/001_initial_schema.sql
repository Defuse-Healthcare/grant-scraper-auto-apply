-- 001_initial_schema.sql
-- Grant Agent — Defuse Healthcare
-- Run against your Supabase project via the SQL editor or supabase db push.
-- All timestamps are UTC. UUIDs use gen_random_uuid() (available in Postgres 13+).

-- ---------------------------------------------------------------------------
-- Enable pgcrypto if gen_random_uuid is not already available
-- ---------------------------------------------------------------------------
create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------------
-- sources
-- Represents a single scrape target (one entry per grant portal/page).
-- ---------------------------------------------------------------------------
create table sources (
  id              uuid primary key default gen_random_uuid(),
  name            text not null,
  url             text not null,
  category        text not null check (category in (
                    'student', 'federal_ca', 'federal_us',
                    'foundation', 'university', 'accelerator'
                  )),
  country         text,
  scrape_mode     text not null check (scrape_mode in (
                    'playwright', 'rss', 'api', 'user_assisted'
                  )),
  enabled         boolean not null default true,
  last_scraped_at timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- grants
-- One row per discovered grant opportunity.
-- ---------------------------------------------------------------------------
create table grants (
  id              uuid primary key default gen_random_uuid(),
  source_id       uuid not null references sources (id) on delete restrict,
  external_id     text,                          -- source-side identifier
  name            text not null,
  url             text,
  category        text not null check (category in (
                    'student', 'startup', 'research', 'digital_health', 'other'
                  )),
  country         text,
  deadline        timestamptz,
  amount_min      numeric check (amount_min >= 0),
  amount_max      numeric check (amount_max >= 0),
  eligibility_raw text,                          -- raw scraped eligibility text
  fit_score       int  check (fit_score between 0 and 100),
  fit_rationale   text,
  status          text not null default 'new' check (status in (
                    'new', 'drafting', 'needs_input', 'ready',
                    'submitted', 'skipped', 'won', 'lost'
                  )),
  raw_html_path   text,                          -- Supabase Storage key
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),

  unique (source_id, external_id)
);

-- ---------------------------------------------------------------------------
-- applications
-- One row per grant application (a grant can have at most one live application).
-- ---------------------------------------------------------------------------
create table applications (
  id                  uuid primary key default gen_random_uuid(),
  grant_id            uuid not null references grants (id) on delete restrict,
  submission_mode     text not null check (submission_mode in (
                        'web_form', 'pdf_upload', 'email'
                      )),
  submitted_at        timestamptz,
  confirmation        text,                      -- confirmation ref from funder
  final_artifact_path text,                      -- Storage key for final PDF/email
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),

  unique (grant_id)                              -- one application per grant
);

-- ---------------------------------------------------------------------------
-- fields
-- One row per question in an application.
-- ---------------------------------------------------------------------------
create table fields (
  id              uuid primary key default gen_random_uuid(),
  application_id  uuid not null references applications (id) on delete cascade,
  field_key       text not null,                 -- normalized name e.g. 'project_summary'
  prompt_text     text,                          -- question as posed by the source
  answer          text,
  source_section  text,                          -- prospectus section the answer pulled from
  is_sensitive    boolean not null default false,
  status          text not null default 'needs_input' check (status in (
                    'auto_filled', 'needs_input', 'confirmed', 'edited'
                  )),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- sms_messages
-- Every inbound and outbound SMS. Never deleted — source of truth for SMS state.
-- ---------------------------------------------------------------------------
create table sms_messages (
  id          uuid primary key default gen_random_uuid(),
  direction   text not null check (direction in ('out', 'in')),
  phone       text not null,                     -- E.164
  grant_id    uuid references grants (id) on delete set null,
  field_id    uuid references fields (id) on delete set null,
  kind        text not null check (kind in (
                'NEW_GRANT', 'NEED_INPUT', 'READY_TO_SUBMIT',
                'DEADLINE_WARN', 'SUBMITTED', 'ERROR', 'REPLY'
              )),
  body        text not null,
  twilio_sid  text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- audit_log
-- Append-only. No updated_at — audit rows are never modified.
-- ---------------------------------------------------------------------------
create table audit_log (
  id        uuid primary key default gen_random_uuid(),
  actor     text not null check (actor in ('agent', 'system', 'user')),
  action    text not null,                       -- e.g. 'grant.scored', 'sms.sent'
  target    text not null,                       -- e.g. 'grants/<id>'
  metadata  jsonb,                               -- full Claude I/O, SMS bodies, etc.
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- updated_at triggers
-- Keeps updated_at current on every row update (audit_log excluded by design).
-- ---------------------------------------------------------------------------
create or replace function set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger sources_updated_at
  before update on sources
  for each row execute function set_updated_at();

create trigger grants_updated_at
  before update on grants
  for each row execute function set_updated_at();

create trigger applications_updated_at
  before update on applications
  for each row execute function set_updated_at();

create trigger fields_updated_at
  before update on fields
  for each row execute function set_updated_at();

create trigger sms_messages_updated_at
  before update on sms_messages
  for each row execute function set_updated_at();
