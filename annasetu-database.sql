-- ANNA SETU database setup (run once in Supabase > SQL Editor)

-- 1. TABLES
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text,
  city text,
  organisation_name text,
  role text not null default 'donor' check (role in ('donor','ngo','admin')),
  is_suspended boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.donations (
  id uuid primary key default gen_random_uuid(),
  donor_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  category text not null,
  quantity numeric not null check (quantity > 0),
  unit text not null default 'plates',
  prepared_at timestamptz,
  collect_by timestamptz not null,
  storage_info text,
  address text not null,
  city text not null,
  instructions text,
  image_url text,
  status text not null default 'available' check (status in ('available','reserved','collected','removed')),
  created_at timestamptz not null default now()
);

create table public.donation_requests (
  id uuid primary key default gen_random_uuid(),
  donation_id uuid not null references public.donations(id) on delete cascade,
  ngo_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','rejected','collected')),
  created_at timestamptz not null default now(),
  unique (donation_id, ngo_id)
);

-- 2. HELPER FUNCTIONS (security definer avoids permission loops)
create or replace function public.is_admin() returns boolean
language sql security definer set search_path = public stable as
$$ select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin') $$;

create or replace function public.my_role() returns text
language sql security definer set search_path = public stable as
$$ select role from public.profiles where id = auth.uid() and is_suspended = false $$;

create or replace function public.owns_donation(did uuid) returns boolean
language sql security definer set search_path = public stable as
$$ select exists (select 1 from public.donations where id = did and donor_id = auth.uid()) $$;

create or replace function public.requested_by_me(did uuid) returns boolean
language sql security definer set search_path = public stable as
$$ select exists (select 1 from public.donation_requests where donation_id = did and ngo_id = auth.uid()) $$;

create or replace function public.donation_is_available(did uuid) returns boolean
language sql security definer set search_path = public stable as
$$ select exists (select 1 from public.donations where id = did and status = 'available' and collect_by > now()) $$;

-- 3. AUTO-CREATE PROFILE ON SIGN-UP (only donor or ngo allowed; admin is never allowed here)
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as
$$
begin
  insert into public.profiles (id, full_name, phone, city, organisation_name, role)
  values (
    new.id,
    new.raw_user_meta_data->>'full_name',
    new.raw_user_meta_data->>'phone',
    new.raw_user_meta_data->>'city',
    new.raw_user_meta_data->>'organisation_name',
    case when new.raw_user_meta_data->>'role' = 'ngo' then 'ngo' else 'donor' end
  );
  return new;
end;
$$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- 4. ROW LEVEL SECURITY
alter table public.profiles enable row level security;
alter table public.donations enable row level security;
alter table public.donation_requests enable row level security;

-- profiles
create policy "profiles_read" on public.profiles for select to authenticated using (
  id = auth.uid()
  or public.is_admin()
  or exists (select 1 from public.donation_requests r where r.ngo_id = profiles.id and public.owns_donation(r.donation_id))
  or exists (select 1 from public.donation_requests r join public.donations d on d.id = r.donation_id
             where r.ngo_id = auth.uid() and r.status in ('accepted','collected') and d.donor_id = profiles.id)
);
create policy "profiles_admin_update" on public.profiles for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- donations
create policy "donations_read" on public.donations for select to authenticated using (
  status = 'available'
  or donor_id = auth.uid()
  or public.is_admin()
  or public.requested_by_me(id)
);
create policy "donations_insert" on public.donations for insert to authenticated with check (
  donor_id = auth.uid() and public.my_role() = 'donor'
);
create policy "donations_update" on public.donations for update to authenticated
  using (donor_id = auth.uid() or public.is_admin())
  with check (donor_id = auth.uid() or public.is_admin());

-- requests
create policy "requests_read" on public.donation_requests for select to authenticated using (
  ngo_id = auth.uid() or public.owns_donation(donation_id) or public.is_admin()
);
create policy "requests_insert" on public.donation_requests for insert to authenticated with check (
  ngo_id = auth.uid() and public.my_role() = 'ngo' and public.donation_is_available(donation_id)
);

-- 5. SAFE ACTIONS (the only way to change request status)
create or replace function public.respond_request(req_id uuid, accept boolean) returns void
language plpgsql security definer set search_path = public as
$$
declare did uuid;
begin
  select r.donation_id into did from public.donation_requests r
   join public.donations d on d.id = r.donation_id
   where r.id = req_id and d.donor_id = auth.uid() and r.status = 'pending';
  if did is null then raise exception 'Request not found or already handled'; end if;
  if accept then
    update public.donation_requests set status = 'accepted' where id = req_id;
    update public.donation_requests set status = 'rejected' where donation_id = did and id <> req_id and status = 'pending';
    update public.donations set status = 'reserved' where id = did;
  else
    update public.donation_requests set status = 'rejected' where id = req_id;
  end if;
end;
$$;

create or replace function public.confirm_collection(req_id uuid) returns void
language plpgsql security definer set search_path = public as
$$
declare did uuid;
begin
  select donation_id into did from public.donation_requests
   where id = req_id and ngo_id = auth.uid() and status = 'accepted';
  if did is null then raise exception 'Request not found or not accepted'; end if;
  update public.donation_requests set status = 'collected' where id = req_id;
  update public.donations set status = 'collected' where id = did;
end;
$$;

-- 6. PUBLIC IMPACT NUMBERS FOR THE LANDING PAGE
create or replace function public.get_public_stats() returns json
language sql security definer set search_path = public stable as
$$
  select json_build_object(
    'donations', (select count(*) from public.donations where status <> 'removed'),
    'completed', (select count(*) from public.donations where status = 'collected'),
    'portions', (select coalesce(sum(quantity),0) from public.donations where status = 'collected'),
    'donors', (select count(*) from public.profiles where role = 'donor'),
    'ngos', (select count(*) from public.profiles where role = 'ngo')
  )
$$;
grant execute on function public.get_public_stats() to anon, authenticated;

-- 7. PHOTO STORAGE
insert into storage.buckets (id, name, public) values ('food-images', 'food-images', true)
on conflict (id) do nothing;

create policy "food_images_public_read" on storage.objects for select using (bucket_id = 'food-images');
create policy "food_images_upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'food-images' and (storage.foldername(name))[1] = auth.uid()::text);
