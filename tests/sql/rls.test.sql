select has_table_privilege('authenticated', 'public.transfers', 'select') as authenticated_can_select_transfers;
select relrowsecurity
from pg_class
where oid = 'public.transfers'::regclass;
