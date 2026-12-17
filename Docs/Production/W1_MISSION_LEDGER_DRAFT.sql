-- Discussion draft only. No client grants. Account gateway must authenticate
-- the owner and verify gameplay, catalog status and server week before writing.
-- Lock the account first. Insert the receipt ON CONFLICT DO NOTHING RETURNING
-- goal_id. Only a returned row may advance Renown, balances or inventory.
-- Commit all changes together, including any node awards.
create table w1_mission_accounts (
    owner uuid primary key,
    renown bigint not null default 0 check (renown >= 0),
    free_gems_earned integer not null default 0 check (free_gems_earned between 0 and 125),
    free_gem_balance integer not null default 0 check (free_gem_balance between 0 and free_gems_earned),
    tokens jsonb not null default '{}'
);
create table w1_mission_progress (
    owner uuid references w1_mission_accounts,
    goal_id text,
    progress jsonb not null,
    primary key (owner, goal_id)
);
create table w1_reward_receipts (
    owner uuid references w1_mission_accounts,
    goal_id text,
    rewards jsonb not null,
    granted_at timestamptz not null default now(),
    primary key (owner, goal_id)
);
create table w1_gem_ledger (
    owner uuid references w1_mission_accounts,
    receipt_id text,
    delta integer not null check (delta <> 0),
    primary key (owner, receipt_id)
);
-- Calendar credits must use the same journal. A debit never reopens allowance.
create function w1_post_free_gems() returns trigger language plpgsql as $$
begin
    update w1_mission_accounts
       set free_gems_earned = free_gems_earned + greatest(new.delta,0),
           free_gem_balance = free_gem_balance + new.delta
     where owner = new.owner;
    return new;
end
$$;
create trigger w1_post_free_gems after insert on w1_gem_ledger
    for each row execute function w1_post_free_gems();
alter table w1_mission_accounts enable row level security;
alter table w1_mission_progress enable row level security;
alter table w1_reward_receipts enable row level security;
alter table w1_gem_ledger enable row level security;
