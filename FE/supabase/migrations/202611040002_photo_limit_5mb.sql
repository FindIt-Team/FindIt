-- Increase only this private photo bucket's file limit; keep MIME/access settings.
update storage.buckets
set file_size_limit = 5242880
where id = 'findit-item-photos';
