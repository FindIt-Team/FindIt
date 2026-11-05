-- Private photo bucket only. No anonymous/client storage policies are granted.
-- All access goes through item-photos, which verifies Firebase identity.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('findit-item-photos', 'findit-item-photos', false, 2097152,
        array['image/jpeg', 'image/png'])
on conflict (id) do nothing;
