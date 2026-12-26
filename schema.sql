-- DUKA SaaS foundation for the existing Garage Operations Supabase project.
-- Run this file in Supabase SQL Editor. Never put the service-role key in the browser.

create extension if not exists pgcrypto;

create table if not exists public.duka_shops (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  slug text not null unique,
  phone text,
  location text,
  currency text not null default 'KES',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.duka_products (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.duka_shops(id) on delete cascade,
  name text not null,
  brand text,
  category text not null default 'Other',
  unit text,
  price numeric(12,2) not null default 0 check (price >= 0),
  stock_qty numeric(12,2) not null default 0 check (stock_qty >= 0),
  image_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.duka_orders (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.duka_shops(id) on delete cascade,
  customer_name text,
  customer_phone text,
  delivery_address text,
  status text not null default 'pending' check (status in ('pending','confirmed','packed','completed','cancelled')),
  total numeric(12,2) not null default 0 check (total >= 0),
  notes text,
  created_at timestamptz not null default now()
);

create table if not exists public.duka_order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.duka_orders(id) on delete cascade,
  product_id uuid references public.duka_products(id) on delete set null,
  product_name text not null,
  quantity numeric(12,2) not null check (quantity > 0),
  unit_price numeric(12,2) not null check (unit_price >= 0),
  line_total numeric(12,2) not null check (line_total >= 0)
);

create table if not exists public.duka_subscriptions (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null unique references public.duka_shops(id) on delete cascade,
  plan text not null default 'starter' check (plan in ('starter','basic','business','premium')),
  status text not null default 'trial' check (status in ('trial','active','past_due','cancelled')),
  monthly_price numeric(12,2) not null default 0,
  started_at timestamptz not null default now(),
  renews_at timestamptz
);

alter table public.duka_shops enable row level security;
alter table public.duka_products enable row level security;
alter table public.duka_orders enable row level security;
alter table public.duka_order_items enable row level security;
alter table public.duka_subscriptions enable row level security;

drop policy if exists "duka shop owner manages shop" on public.duka_shops;
create policy "duka shop owner manages shop" on public.duka_shops
for all to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());

drop policy if exists "public can view shops" on public.duka_shops;
create policy "public can view shops" on public.duka_shops
for select to anon, authenticated using (true);

drop policy if exists "public can view active products" on public.duka_products;
create policy "public can view active products" on public.duka_products
for select to anon, authenticated using (is_active = true);

drop policy if exists "shop owner manages products" on public.duka_products;
create policy "shop owner manages products" on public.duka_products
for all to authenticated using (
  exists (select 1 from public.duka_shops s where s.id = shop_id and s.owner_id = auth.uid())
) with check (
  exists (select 1 from public.duka_shops s where s.id = shop_id and s.owner_id = auth.uid())
);

drop policy if exists "shop owner manages orders" on public.duka_orders;
create policy "shop owner manages orders" on public.duka_orders
for all to authenticated using (
  exists (select 1 from public.duka_shops s where s.id = shop_id and s.owner_id = auth.uid())
) with check (
  exists (select 1 from public.duka_shops s where s.id = shop_id and s.owner_id = auth.uid())
);

drop policy if exists "public can place orders" on public.duka_orders;
create policy "public can place orders" on public.duka_orders
for insert to anon, authenticated with check (true);

drop policy if exists "shop owner manages order items" on public.duka_order_items;
create policy "shop owner manages order items" on public.duka_order_items
for all to authenticated using (
  exists (select 1 from public.duka_orders o join public.duka_shops s on s.id=o.shop_id
          where o.id=order_id and s.owner_id=auth.uid())
) with check (
  exists (select 1 from public.duka_orders o join public.duka_shops s on s.id=o.shop_id
          where o.id=order_id and s.owner_id=auth.uid())
);

drop policy if exists "public can add order items" on public.duka_order_items;
create policy "public can add order items" on public.duka_order_items
for insert to anon, authenticated with check (
  exists (select 1 from public.duka_orders o where o.id=order_id)
);

drop policy if exists "shop owner reads subscription" on public.duka_subscriptions;
create policy "shop owner reads subscription" on public.duka_subscriptions
for select to authenticated using (
  exists (select 1 from public.duka_shops s where s.id=shop_id and s.owner_id=auth.uid())
);

grant usage on schema public to anon, authenticated;
grant select on public.duka_shops, public.duka_products to anon, authenticated;
grant insert on public.duka_orders, public.duka_order_items to anon, authenticated;
grant all on public.duka_shops, public.duka_products, public.duka_orders, public.duka_order_items to authenticated;
grant select on public.duka_subscriptions to authenticated;
