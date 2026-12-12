set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-A"}', false);
select set_config('test.request_id', public.send_friend_request('uid-B')::text, false);
do $$
begin
  if (select count(*) from public.friend_requests where status='pending') <> 1 then raise exception 'A cannot see outgoing request'; end if;
  begin
    perform public.respond_friend_request(current_setting('test.request_id')::uuid, true);
    raise exception 'Sender A accepted its own request';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.send_friend_request('uid-A');
    raise exception 'Self-friend request was accepted';
  exception when invalid_parameter_value then null;
  end;
end $$;
reset role;

set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-C"}', false);
do $$
begin
  if (select count(*) from public.friend_requests) <> 0 then raise exception 'C read another pair request'; end if;
  begin
    perform public.respond_friend_request(current_setting('test.request_id')::uuid, true);
    raise exception 'C responded to another pair request';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-B"}', false);
do $$ begin
  if (select count(*) from public.friend_requests where status='pending') <> 1 then raise exception 'B cannot see incoming request'; end if;
end $$;
select public.respond_friend_request(current_setting('test.request_id')::uuid, true);
do $$ begin
  if (select count(*) from public.friendships) <> 1 then raise exception 'B does not see reciprocal friendship'; end if;
end $$;
reset role;

set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-A"}', false);
do $$ begin
  if (select count(*) from public.friendships) <> 1 then raise exception 'A does not see reciprocal friendship'; end if;
end $$;
reset role;

set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/another-project","sub":"uid-A"}', false);
do $$
begin
  if public.firebase_uid() is not null then raise exception 'Foreign issuer accepted'; end if;
  if (select count(*) from public.friendships) <> 0 then raise exception 'Foreign issuer read friendships'; end if;
  begin
    perform public.send_friend_request('uid-B');
    raise exception 'Foreign issuer wrote a request';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-A"}', false);
select public.remove_friendship('uid-B');
reset role;
set role anon;
select set_config('request.jwt.claims', '{"iss":"https://securetoken.google.com/roqksa","sub":"uid-B"}', false);
do $$ begin
  if (select count(*) from public.friendships) <> 0 then raise exception 'Reciprocal friendship row remained'; end if;
end $$;
reset role;

set role anon;
select set_config('request.jwt.claims', '{}', false);
do $$
begin
  if public.firebase_uid() is not null then raise exception 'Missing token accepted'; end if;
  begin
    perform public.send_friend_request('uid-B');
    raise exception 'Missing token wrote a request';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
select 'PASS: participant RLS, Firebase issuer, request acceptance, reciprocal rows, removal, invalid token rejection' as result;
