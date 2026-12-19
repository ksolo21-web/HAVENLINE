-- Design only. No client writes or deployment. A future trusted service must
-- lock the account, validate the quote, re-check ownership, insert the receipt
-- and apply the wallet and inventory mutations in ONE transaction. For a
-- duplicate request return the original result only if the SKU and price match.
-- Derive the owner role from verified server binding for each request. Audit
-- GM_ZERO_COST_CLAIM separately from revenue. Never trust imported roles.
begin;
create schema if not exists havenline_store;
revoke all on schema havenline_store from public;
create table havenline_store.wallet (
  account_id uuid primary key references auth.users on delete cascade,
  gems bigint not null default 0 check (gems >= 0),
  revision bigint not null default 0,
  promo_opt_out boolean not null default false
);
create table havenline_store.receipts (
  account_id uuid references havenline_store.wallet on delete cascade,
  request_id text not null,
  sku text not null,
  grant_type text not null check (grant_type in ('PREVIEW','GM_ZERO_COST_CLAIM')),
  gems_spent bigint not null check (gems_spent >= 0),
  charged_cents integer not null default 0 check (charged_cents = 0),
  result jsonb not null,
  issued_at timestamptz not null default now(),
  primary key (account_id, request_id),
  check (grant_type <> 'GM_ZERO_COST_CLAIM' or gems_spent = 0)
);
create table havenline_store.inventory (
  account_id uuid references havenline_store.wallet on delete cascade,
  sku text not null,
  quantity bigint not null check (quantity >= 0),
  equipped_slot text,
  primary key (account_id, sku),
  unique (account_id, equipped_slot)
);
create table havenline_store.subscriptions (
  account_id uuid primary key references havenline_store.wallet on delete cascade,
  plan text not null check (plan in ('camp_club','camp_club_vip')),
  vip_level integer not null check (vip_level between 0 and 5),
  expires_at timestamptz not null,
  cancelled_at timestamptz
);
create table havenline_store.calendar_claims (
  account_id uuid references havenline_store.wallet on delete cascade,
  utc_day date not null default (now() at time zone 'UTC')::date,
  track text not null check (track in ('free','member')),
  login_day integer not null check (login_day between 1 and 30),
  reward jsonb not null,
  primary key (account_id, utc_day, track)
);
alter table havenline_store.wallet enable row level security;
alter table havenline_store.inventory enable row level security;
alter table havenline_store.receipts enable row level security;
alter table havenline_store.calendar_claims enable row level security;
alter table havenline_store.subscriptions enable row level security;
rollback;
