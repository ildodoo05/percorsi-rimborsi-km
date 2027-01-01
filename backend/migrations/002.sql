insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('percorsi','percorsi',false,52428800,array['application/json']);
create policy percorsi_leggi on storage.objects for select to authenticated
using(bucket_id='percorsi' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy percorsi_scrivi on storage.objects for insert to authenticated
with check(bucket_id='percorsi' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy percorsi_elimina on storage.objects for delete to authenticated
using(bucket_id='percorsi' and (storage.foldername(name))[1]=(select auth.uid())::text);
