\\set ON_ERROR_STOP on
-- A sends a request to B.
set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-A"}', false);
select public.send_friend_request('uid-B') as request_id \\gset
reset role;

-- C must not see A/B's request or respond to it.
set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-C"}', false);
do $$
begin
  if (select count(*) from public.friend_requests) <> 0 then
    raise exception 'C unexpectedly read another pair request';
  end if;
  begin
    perform public.respond_friend_request(:'request_id'::uuid, true);
    raise exception 'C unexpectedly responded to A/B request';
  exception when insufficient_privilege then
    null;
  end;
end $$;
reset role;

-- B alone can accept; then both A and B see one reciprocal friendship.
set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-B"}', false);
do $$
begin
  if (select count(*) from public.friend_requests where status = 'pending') <> 1 then
    raise exception 'B should see the incoming request';
  end if;
end $$;
select public.respond_friend_request(:'request_id'::uuid, true);
do $$
begin
  if (select count(*) from public.friendships) <> 1 then
    raise exception 'B should see exactly one friendship row';
  end if;
end $$;
reset role;

set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-A"}', false);
do $$
begin
  if (select count(*) from public.friendships) <> 1 then
    raise exception 'A should see exactly one friendship row';
  end if;
end $$;
reset role;

-- An invalid Firebase issuer must see no data and cannot call write RPCs.
set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/another-project","sub":"uid-A"}', false);
do $$
begin
  if public.firebase_uid() is not null then
    raise exception 'Foreign issuer was accepted';
  end if;
  if (select count(*) from public.friendships) <> 0 then
    raise exception 'Foreign issuer read friendship rows';
  end if;
  begin
    perform public.send_friend_request('uid-B');
    raise exception 'Foreign issuer created a request';
  exception when insufficient_privilege then
    null;
  end;
end $$;
reset role;

-- A removes the friendship; both directions disappear for B as well.
set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-A"}', false);
select public.remove_friendship('uid-B');
reset role;
set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-B"}', false);
do $$
begin
  if (select count(*) from public.friendships) <> 0 then
    raise exception 'Removing friendship did not remove reciprocal row';
  end if;
end $$;
reset role;

-- Anonymous/no-token access is denied.
set role anon;
select set_config('request.jwt.claims', '{}', false);
do $$
begin
  if public.firebase_uid() is not null then
    raise exception 'Missing token was accepted';
  end if;
  begin
    perform public.send_friend_request('uid-B');
    raise exception 'Missing token created a request';
  exception when insufficient_privilege then
    null;
  end;
end $$;
reset role;

select 'PASS: Firebase issuer, participant RLS, request acceptance, reciprocal friendship, removal, and invalid-token rejection' as result;
