create table public.percorsi(
 owner uuid primary key references auth.users on delete cascade,
 rev bigint not null check(rev>0),
 payload text not null check(octet_length(payload)<=20971520)
);
alter table public.percorsi enable row level security;
revoke all on public.percorsi from public,anon,authenticated;
grant select,insert,update,delete on public.percorsi to authenticated;
create policy solo_proprietario on public.percorsi for all to authenticated
using ((select auth.uid())=owner) with check ((select auth.uid())=owner);
