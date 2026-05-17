select has_table_privilege('authenticated', 'public.transfers', 'select') as authenticated_can_select_transfers;
select relrowsecurity
from pg_class
where oid = 'public.transfers'::regclass;

select policyname, cmd, with_check
from pg_policies
where schemaname = 'public'
  and tablename = 'profiles'
  and policyname in ('profiles_insert_self_merchant', 'profiles_update_self_names');

select conname
from pg_constraint
where conrelid = 'public.transfers'::regclass
  and conname = 'transfers_amount_fee_net_check';
