-- Roqksa friends POC: Firebase ID tokens are mapped to Postgres anon.
-- This migration is intentionally isolated; do not apply to production before review.
create or replace function public.firebase_uid()
returns text
language sql
stable
security invoker
set search_path = ''
as $$
  select case
    when (auth.jwt() ->> 'iss') = 'https://securetoken.google.com/roqksa'
     and nullif(auth.jwt() ->> 'sub', '') is not null
    then auth.jwt() ->> 'sub'
    else null
  end;
$$;

create table if not exists public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  sender_uid text not null,
  receiver_uid text not null,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint friend_requests_distinct_users check (sender_uid <> receiver_uid)
);

create unique index if not exists friend_requests_one_pending_pair
  on public.friend_requests (sender_uid, receiver_uid)
  where status = 'pending';

create table if not exists public.friendships (
  user_uid text not null,
  friend_uid text not null,
  created_at timestamptz not null default now(),
  primary key (user_uid, friend_uid),
  constraint friendships_distinct_users check (user_uid <> friend_uid)
);

alter table public.friend_requests enable row level security;
alter table public.friendships enable row level security;

drop policy if exists friend_requests_read_participant on public.friend_requests;
create policy friend_requests_read_participant
  on public.friend_requests for select to anon
  using (public.firebase_uid() is not null
    and public.firebase_uid() in (sender_uid, receiver_uid));

drop policy if exists friendships_read_owner on public.friendships;
create policy friendships_read_owner
  on public.friendships for select to anon
  using (public.firebase_uid() is not null and user_uid = public.firebase_uid());

revoke all on public.friend_requests, public.friendships from public, anon, authenticated;
grant select on public.friend_requests, public.friendships to anon;

create or replace function public.send_friend_request(p_receiver_uid text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sender_uid text := public.firebase_uid();
  v_request_id uuid;
begin
  if v_sender_uid is null then
    raise insufficient_privilege using message = 'Valid Roqksa Firebase identity required';
  end if;
  if nullif(trim(p_receiver_uid), '') is null or p_receiver_uid = v_sender_uid then
    raise invalid_parameter_value using message = 'Invalid friend recipient';
  end if;

  insert into public.friend_requests(sender_uid, receiver_uid)
  values (v_sender_uid, p_receiver_uid)
  returning id into v_request_id;
  return v_request_id;
end;
$$;

create or replace function public.respond_friend_request(p_request_id uuid, p_accept boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid text := public.firebase_uid();
  v_request public.friend_requests%rowtype;
begin
  if v_uid is null then
    raise insufficient_privilege using message = 'Valid Roqksa Firebase identity required';
  end if;

  select * into v_request
  from public.friend_requests
  where id = p_request_id and receiver_uid = v_uid and status = 'pending'
  for update;

  if not found then
    raise insufficient_privilege using message = 'Request not available to this user';
  end if;

  update public.friend_requests
     set status = case when p_accept then 'accepted' else 'rejected' end,
         updated_at = now()
   where id = p_request_id;

  if p_accept then
    insert into public.friendships(user_uid, friend_uid)
    values (v_request.sender_uid, v_request.receiver_uid),
           (v_request.receiver_uid, v_request.sender_uid)
    on conflict do nothing;
  end if;
end;
$$;

create or replace function public.remove_friendship(p_friend_uid text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid text := public.firebase_uid();
begin
  if v_uid is null then
    raise insufficient_privilege using message = 'Valid Roqksa Firebase identity required';
  end if;
  if nullif(trim(p_friend_uid), '') is null or p_friend_uid = v_uid then
    raise invalid_parameter_value using message = 'Invalid friend';
  end if;

  delete from public.friendships
   where (user_uid = v_uid and friend_uid = p_friend_uid)
      or (user_uid = p_friend_uid and friend_uid = v_uid);
end;
$$;

revoke all on function public.firebase_uid() from public;
revoke all on function public.send_friend_request(text) from public;
revoke all on function public.respond_friend_request(uuid, boolean) from public;
revoke all on function public.remove_friendship(text) from public;
grant execute on function public.firebase_uid() to anon;
grant execute on function public.send_friend_request(text) to anon;
grant execute on function public.respond_friend_request(uuid, boolean) to anon;
grant execute on function public.remove_friendship(text) to anon;
