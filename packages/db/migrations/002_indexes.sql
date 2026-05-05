-- 002_indexes.sql
-- Performance indexes for the Grant Agent dashboard and worker queries.

-- ---------------------------------------------------------------------------
-- grants
-- Dashboard filters by status + deadline; workers query by source + external_id.
-- ---------------------------------------------------------------------------
create index grants_status_deadline_idx
  on grants (status, deadline asc nulls last);

create index grants_source_id_idx
  on grants (source_id);

create index grants_fit_score_idx
  on grants (fit_score desc nulls last)
  where fit_score is not null;

-- ---------------------------------------------------------------------------
-- applications
-- Looked up almost always through grant_id.
-- ---------------------------------------------------------------------------
create index applications_grant_id_idx
  on applications (grant_id);

-- ---------------------------------------------------------------------------
-- fields
-- The /grants/:id/edit view loads all fields for one application at once.
-- Sensitive-field check queries by is_sensitive.
-- ---------------------------------------------------------------------------
create index fields_application_id_idx
  on fields (application_id);

create index fields_application_sensitive_idx
  on fields (application_id, is_sensitive)
  where is_sensitive = true;

-- ---------------------------------------------------------------------------
-- sms_messages
-- SMS thread view loads by grant; inbound webhook queries most-recent outbound
-- per grant to match replies.
-- ---------------------------------------------------------------------------
create index sms_grant_direction_idx
  on sms_messages (grant_id, direction, created_at desc)
  where grant_id is not null;

create index sms_kind_created_idx
  on sms_messages (kind, created_at desc);

-- ---------------------------------------------------------------------------
-- audit_log
-- /audit page and per-grant audit sidebar both query by target prefix.
-- ---------------------------------------------------------------------------
create index audit_log_target_idx
  on audit_log (target, created_at desc);

create index audit_log_actor_action_idx
  on audit_log (actor, action, created_at desc);
