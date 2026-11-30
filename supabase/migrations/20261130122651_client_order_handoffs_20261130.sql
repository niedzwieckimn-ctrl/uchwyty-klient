-- Customer's own handover mark. It does not change the warehouse order status.
create table public.client_order_handoffs (
    order_id bigint primary key references public.orders(id) on delete cascade,
    status text not null default 'unissued'
        check (status in ('unissued', 'partial', 'issued')),
    updated_by uuid not null default auth.uid(),
    updated_at timestamptz not null default now()
);

create function public.set_client_order_handoff_audit()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
    new.updated_by := auth.uid();
    new.updated_at := now();
    return new;
end;
$$;

create trigger client_order_handoffs_audit
before insert or update on public.client_order_handoffs
for each row execute function public.set_client_order_handoff_audit();

alter table public.client_order_handoffs enable row level security;

revoke all on public.client_order_handoffs from public, anon, authenticated;
grant select (order_id, status) on public.client_order_handoffs to authenticated;
grant insert (order_id, status) on public.client_order_handoffs to authenticated;
grant update (status) on public.client_order_handoffs to authenticated;
grant all on public.client_order_handoffs to service_role;
revoke all on function public.set_client_order_handoff_audit() from public, anon, authenticated;

create policy client_order_handoffs_select_own
on public.client_order_handoffs for select to authenticated
using (exists (
    select 1 from public.orders o
    join public.client_accounts ca on ca.customer_id = o.customer_id
    where o.id = client_order_handoffs.order_id
      and ca.user_id = (select auth.uid())
      and ca.is_active
));

create policy client_order_handoffs_insert_own
on public.client_order_handoffs for insert to authenticated
with check (exists (
    select 1 from public.orders o
    join public.client_accounts ca on ca.customer_id = o.customer_id
    where o.id = client_order_handoffs.order_id
      and ca.user_id = (select auth.uid())
      and ca.is_active
));

create policy client_order_handoffs_update_own
on public.client_order_handoffs for update to authenticated
using (exists (
    select 1 from public.orders o
    join public.client_accounts ca on ca.customer_id = o.customer_id
    where o.id = client_order_handoffs.order_id
      and ca.user_id = (select auth.uid())
      and ca.is_active
))
with check (exists (
    select 1 from public.orders o
    join public.client_accounts ca on ca.customer_id = o.customer_id
    where o.id = client_order_handoffs.order_id
      and ca.user_id = (select auth.uid())
      and ca.is_active
));

