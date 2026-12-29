create table if not exists public.devices (
  device_id text primary key,
  label text not null,
  cash_drawer_id text not null default 'cash_drawer',
  updated_at timestamptz not null default now()
);

create table if not exists public.accounts (
  device_id text not null references public.devices(device_id) on delete cascade,
  account_id text not null,
  name text not null,
  opening_balance bigint not null default 0,
  updated_at timestamptz not null default now(),
  primary key (device_id, account_id)
);

create table if not exists public.transactions (
  id uuid primary key,
  device_id text not null references public.devices(device_id) on delete cascade,
  tx_date date not null,
  title text not null,
  account_id text not null,
  tx_type text not null,
  modal_out bigint not null default 0,
  sell_in bigint not null default 0,
  account_delta bigint not null default 0,
  cash_delta bigint not null default 0,
  profit bigint not null default 0,
  week_key text not null,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists idx_tx_device_updated
  on public.transactions (device_id, updated_at desc);

create index if not exists idx_tx_week_key
  on public.transactions (week_key);

alter table public.devices enable row level security;
alter table public.accounts enable row level security;
alter table public.transactions enable row level security;

drop policy if exists "allow_authenticated_devices" on public.devices;
drop policy if exists "allow_authenticated_accounts" on public.accounts;
drop policy if exists "allow_authenticated_transactions" on public.transactions;

create policy "allow_authenticated_devices" on public.devices
  for all to authenticated using (true) with check (true);

create policy "allow_authenticated_accounts" on public.accounts
  for all to authenticated using (true) with check (true);

create policy "allow_authenticated_transactions" on public.transactions
  for all to authenticated using (true) with check (true);
