-- KINGO STORE · esquema de base de datos para Supabase
-- Tabla de productos, bucket de imágenes y políticas de seguridad (RLS).
-- Un usuario es administrador si su app_metadata tiene "kingo_admin": true.

create table if not exists public.products (
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  reference   text generated always as ('REF-' || lpad(id::text, 4, '0')) stored,
  name        text not null,
  brand       text,
  description text,
  price       integer not null default 0 check (price >= 0),
  category    text not null default 'Camisetas',
  gender      text check (gender in ('Hombre','Mujer','Unisex')),
  sizes       text[] not null default '{}',
  colors      text[] not null default '{}',
  stock       integer not null default 0 check (stock >= 0),
  image       text,
  active      boolean not null default true
);

create index if not exists products_active_created_idx
  on public.products (active, created_at desc);

create or replace function public.is_kingo_admin()
returns boolean language sql stable as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'kingo_admin')::boolean, false)
$$;

alter table public.products enable row level security;

drop policy if exists "Productos activos visibles" on public.products;
create policy "Productos activos visibles" on public.products
  for select using (active or public.is_kingo_admin());

drop policy if exists "Admin inserta" on public.products;
create policy "Admin inserta" on public.products
  for insert to authenticated with check (public.is_kingo_admin());

drop policy if exists "Admin actualiza" on public.products;
create policy "Admin actualiza" on public.products
  for update to authenticated using (public.is_kingo_admin()) with check (public.is_kingo_admin());

drop policy if exists "Admin elimina" on public.products;
create policy "Admin elimina" on public.products
  for delete to authenticated using (public.is_kingo_admin());

-- Bucket público para fotos (máx. 5 MB, JPG/PNG/WEBP)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 5242880,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

drop policy if exists "Admin sube imagenes" on storage.objects;
create policy "Admin sube imagenes" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'product-images' and public.is_kingo_admin());

drop policy if exists "Admin borra imagenes" on storage.objects;
create policy "Admin borra imagenes" on storage.objects
  for delete to authenticated
  using (bucket_id = 'product-images' and public.is_kingo_admin());

-- Pedidos con código corto: ver migración "orders" en Supabase
-- (tabla public.orders + funciones create_order(jsonb) y get_order(text), security definer)
