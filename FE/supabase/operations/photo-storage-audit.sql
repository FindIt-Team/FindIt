-- Read-only operations check. Run in the FindIt Supabase project's SQL Editor.
-- No file, policy, bucket or database record is changed by these queries.
-- The 1 GiB value below is our monitoring budget; check the project's actual plan separately.
with files as (
  select name, created_at, updated_at,
    case when (metadata->>'size') ~ '^[0-9]{1,15}$'
      then (metadata->>'size')::bigint end as bytes,
    metadata->>'mimetype' as mime
  from storage.objects
  where bucket_id = 'findit-item-photos'
)
select
  count(*) as photo_count,
  coalesce(sum(bytes), 0) as total_bytes,
  round(coalesce(sum(bytes), 0) / 1048576.0, 2) as total_mib,
  round(coalesce(sum(bytes), 0) * 100.0 / 1073741824, 2) as budget_used_percent,
  coalesce(sum(bytes), 0) >= 858993459 as budget_warning,
  count(*) filter (where bytes is null) as unknown_size_count,
  count(*) filter (where bytes > 5242880) as oversized_count,
  count(*) filter (where mime is null or mime not in ('image/jpeg', 'image/png')) as unexpected_mime_count,
  count(*) filter (where name !~ '^[A-Za-z0-9_-]{1,128}/[A-Za-z0-9_-]{1,128}/[a-f0-9]{64}\.(jpg|png)$') as unexpected_path_count,
  min(created_at) as oldest_upload_at,
  max(created_at) as newest_upload_at
from files;

-- Age alone does NOT prove a photo is unused. This is inventory, not a deletion list.
-- Firestore items.imagePath must be cross-checked before considering any cleanup.
select
  count(*) filter (where greatest(created_at, updated_at) < now() - interval '7 days') as older_than_7_days,
  count(*) filter (where greatest(created_at, updated_at) < now() - interval '30 days') as older_than_30_days
from storage.objects
where bucket_id = 'findit-item-photos';

select id, public, file_size_limit, allowed_mime_types
from storage.buckets
where id = 'findit-item-photos';
