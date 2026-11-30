-- One-time baseline as of 2026-11-30. No trigger or rule marks future orders.
-- NULL updated_by records this system migration; customer changes store auth.uid().
alter table public.client_order_handoffs
    alter column updated_by drop not null;

comment on column public.client_order_handoffs.updated_by is
    'NULL means a one-time system backfill; customer changes store the authenticated user id.';

insert into public.client_order_handoffs (order_id, status)
select o.id, 'issued'
from public.orders o
where o.status in ('completed', 'issued')
  and o.customer_id is not null
  and not exists (
      select 1 from public.client_order_handoffs h where h.order_id = o.id
  )
on conflict (order_id) do nothing;

