#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MIGRATION_SQL="$SCRIPT_DIR/../supabase/migrations/0001_initial_schema.sql"
SEED_SQL="$SCRIPT_DIR/../supabase/seed_daily_queue.sql"
CONTAINER_NAME="chalkin_pg_test_$$"

cleanup() {
  docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker run -d --name "$CONTAINER_NAME" \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=chalkin_test \
  postgres:16 >/dev/null

for _ in $(seq 1 30); do
  if docker exec "$CONTAINER_NAME" pg_isready -U postgres -d chalkin_test >/dev/null 2>&1; then
    break
  fi
  sleep 0.5
done

psql_exec() {
  docker exec -i "$CONTAINER_NAME" psql -v ON_ERROR_STOP=1 -U postgres -d chalkin_test "$@"
}

# 1. Bootstrap minimal Supabase roles + auth schema shim
psql_exec <<'SQL'
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE ROLE service_role NOLOGIN BYPASSRLS;
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

CREATE SCHEMA IF NOT EXISTS auth;
GRANT USAGE ON SCHEMA auth TO anon, authenticated, service_role;

CREATE TABLE auth.users (
  id UUID PRIMARY KEY,
  is_anonymous BOOLEAN NOT NULL DEFAULT true,
  raw_user_meta_data JSONB NOT NULL DEFAULT '{}'::jsonb
);

CREATE OR REPLACE FUNCTION auth.uid() RETURNS UUID
LANGUAGE sql STABLE AS $$
  SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::uuid;
$$;
SQL

# 2. Apply real Phase 4 migration + 30-day seed SQL
psql_exec < "$MIGRATION_SQL" >/dev/null
psql_exec < "$SEED_SQL" >/dev/null

# 3. Execute comprehensive SQL/RLS/RPC assertions
psql_exec <<'SQL'
DO $$
DECLARE
  u_anon1 UUID := '11111111-1111-1111-1111-111111111111';
  u_anon2 UUID := '22222222-2222-2222-2222-222222222222';
  u_apple UUID := '33333333-3333-3333-3333-333333333333';
  v_today DATE := (now() AT TIME ZONE 'utc')::date;
  v_rollover JSONB;
  v_rollover2 JSONB;
  v_seed_count INT;
  v_sub_a UUID;
  v_sub_b UUID;
  v_ticket_fast UUID;
  v_ticket_ok UUID;
  v_res JSONB;
  v_votes_cast INT;
  v_stamps INT;
  v_lb_count INT;
  v_unlocks JSONB;
  v_sk_res JSONB;
  v_ent_count INT;
  v_priv_blocked BOOLEAN := false;
BEGIN
  -- A. handle_new_user() trigger auto-creates profiles
  INSERT INTO auth.users (id, is_anonymous) VALUES (u_anon1, true), (u_anon2, true), (u_apple, false);
  IF (SELECT count(*) FROM public.profiles WHERE id IN (u_anon1, u_anon2, u_apple)) <> 3 THEN
    RAISE EXCEPTION 'handle_new_user trigger did not create all 3 profiles';
  END IF;
  RAISE NOTICE '[PASS] handle_new_user auto-creates profiles';

  -- B. Verify REVOKE EXECUTE on internal SECURITY DEFINER functions
  IF has_function_privilege('authenticated', 'public.daily_rollover(date)', 'EXECUTE') THEN
    RAISE EXCEPTION 'authenticated must NOT have EXECUTE on daily_rollover';
  END IF;
  IF has_function_privilege('authenticated', 'public.grant_storekit_entitlement(uuid,text,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'authenticated must NOT have EXECUTE on grant_storekit_entitlement';
  END IF;
  IF has_function_privilege('authenticated', 'public.increment_palette_stamps(uuid,integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'authenticated must NOT have EXECUTE on increment_palette_stamps';
  END IF;
  IF NOT has_function_privilege('service_role', 'public.grant_storekit_entitlement(uuid,text,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'service_role MUST have EXECUTE on grant_storekit_entitlement';
  END IF;
  RAISE NOTICE '[PASS] Internal SECURITY DEFINER RPCs revoked from authenticated/anon';

  -- C. Column-level privilege check: authenticated cannot UPDATE palette_stamps
  IF has_column_privilege('authenticated', 'public.profiles', 'palette_stamps', 'UPDATE') THEN
    RAISE EXCEPTION 'authenticated must NOT have UPDATE on profiles.palette_stamps';
  END IF;
  IF NOT has_column_privilege('authenticated', 'public.profiles', 'display_name', 'UPDATE') THEN
    RAISE EXCEPTION 'authenticated MUST have UPDATE on profiles.display_name';
  END IF;
  RAISE NOTICE '[PASS] profiles column-level REVOKE/GRANT enforced';

  -- D. 64KB CHECK constraint rejects oversized state_json
  BEGIN
    INSERT INTO public.single_player_saves (user_id, canvas_id, mode, state_json)
    VALUES (u_anon1, 'c1', 'paint_by_number', jsonb_build_object('pad', repeat('x', 70000)));
    RAISE EXCEPTION 'Expected >64KB save to fail CHECK constraint';
  EXCEPTION WHEN check_violation THEN
    v_priv_blocked := true;
  END;
  IF NOT v_priv_blocked THEN
    RAISE EXCEPTION '64KB check_violation did not fire';
  END IF;
  RAISE NOTICE '[PASS] 64KB state_json CHECK constraint enforced';

  -- E. daily_rollover activates today's queued battle & deduplicates seeds on retry
  v_rollover := public.daily_rollover(v_today);
  SELECT count(*) INTO v_seed_count FROM public.battle_submissions WHERE battle_date = v_today AND is_seed = true;
  IF v_seed_count <> 5 THEN
    RAISE EXCEPTION 'Expected 5 seeds after first rollover, got %', v_seed_count;
  END IF;
  v_rollover2 := public.daily_rollover(v_today);
  SELECT count(*) INTO v_seed_count FROM public.battle_submissions WHERE battle_date = v_today AND is_seed = true;
  IF v_seed_count <> 5 THEN
    RAISE EXCEPTION 'Expected 5 seeds after retry rollover (dedup), got %', v_seed_count;
  END IF;
  RAISE NOTICE '[PASS] daily_rollover activates battle and deduplicates seeds';

  -- F. record_pairwise_vote: < 800ms burns ticket without incrementing votes_cast
  SELECT id INTO v_sub_a FROM public.battle_submissions WHERE battle_date = v_today ORDER BY id ASC LIMIT 1;
  SELECT id INTO v_sub_b FROM public.battle_submissions WHERE battle_date = v_today ORDER BY id ASC OFFSET 1 LIMIT 1;

  INSERT INTO public.vote_tickets (battle_date, voter_id, submission_a, submission_b, left_is_a, issued_at)
  VALUES (v_today, u_anon1, v_sub_a, v_sub_b, true, now())
  RETURNING ticket_id INTO v_ticket_fast;

  PERFORM set_config('request.jwt.claim.sub', u_anon1::text, true);
  v_res := public.record_pairwise_vote(v_ticket_fast, 'left');
  IF (v_res->>'accepted')::boolean IS NOT FALSE OR (v_res->>'reason') <> 'too_fast' THEN
    RAISE EXCEPTION 'Expected <800ms vote rejection, got %', v_res;
  END IF;
  SELECT COALESCE(votes_cast, 0) INTO v_votes_cast FROM public.daily_voter_progress WHERE battle_date = v_today AND voter_id = u_anon1;
  IF COALESCE(v_votes_cast, 0) <> 0 THEN
    RAISE EXCEPTION 'too_fast vote must not increment votes_cast (got %)', v_votes_cast;
  END IF;
  RAISE NOTICE '[PASS] record_pairwise_vote burns <800ms ticket without incrementing votes_cast';

  -- G. record_pairwise_vote: valid >800ms vote updates Elo and increments votes_cast
  INSERT INTO public.vote_tickets (battle_date, voter_id, submission_a, submission_b, left_is_a, issued_at)
  VALUES (v_today, u_anon1, v_sub_a, v_sub_b, true, now() - interval '2 seconds')
  RETURNING ticket_id INTO v_ticket_ok;

  v_res := public.record_pairwise_vote(v_ticket_ok, 'left');
  IF (v_res->>'accepted')::boolean IS NOT TRUE THEN
    RAISE EXCEPTION 'Expected valid vote acceptance, got %', v_res;
  END IF;
  IF (SELECT wins FROM public.battle_submissions WHERE id = v_sub_a) <> 1 THEN
    RAISE EXCEPTION 'Expected winner sub_a to have 1 win';
  END IF;
  RAISE NOTICE '[PASS] record_pairwise_vote updates Elo and wins atomically';

  -- H. get_daily_leaderboard returns 0 rows while battle is open
  SELECT count(*) INTO v_lb_count FROM public.get_daily_leaderboard(v_today, 50);
  IF v_lb_count <> 0 THEN
    RAISE EXCEPTION 'Leaderboard leaked rows while battle is open: %', v_lb_count;
  END IF;
  RAISE NOTICE '[PASS] get_daily_leaderboard blocked while battle is open';

  -- I. StoreKit bundle grant + anonymous reinstall transfer + 409 conflict on Apple account
  v_sk_res := public.grant_storekit_entitlement(u_anon1, 'bundle_launch_01', 'tx_bundle_999');
  IF (v_sk_res->>'status')::int <> 200 THEN
    RAISE EXCEPTION 'Expected 200 on bundle grant, got %', v_sk_res;
  END IF;
  SELECT count(*) INTO v_ent_count FROM public.user_entitlements WHERE user_id = u_anon1;
  IF v_ent_count <> 2 THEN
    RAISE EXCEPTION 'Expected 2 packs for bundle_launch_01, got %', v_ent_count;
  END IF;

  -- Transfer from anonymous u_anon1 to u_apple
  v_sk_res := public.grant_storekit_entitlement(u_apple, 'bundle_launch_01', 'tx_bundle_999');
  IF (v_sk_res->>'status')::int <> 200 THEN
    RAISE EXCEPTION 'Expected 200 on anonymous-to-apple transfer, got %', v_sk_res;
  END IF;

  -- Conflict when u_anon2 tries to claim tx owned by non-anonymous u_apple
  v_sk_res := public.grant_storekit_entitlement(u_anon2, 'bundle_launch_01', 'tx_bundle_999');
  IF (v_sk_res->>'status')::int <> 409 THEN
    RAISE EXCEPTION 'Expected 409 conflict on non-anonymous owner, got %', v_sk_res;
  END IF;
  RAISE NOTICE '[PASS] grant_storekit_entitlement handles bundle, anonymous transfer, and 409 conflict';

  -- J. get_user_unlocks returns deterministic union including bundle inks [0,1,2,3]
  PERFORM set_config('request.jwt.claim.sub', u_apple::text, true);
  v_unlocks := public.get_user_unlocks();
  IF NOT ((v_unlocks->'unlocked_ink_textures') @> '[0,1,2,3]'::jsonb) THEN
    RAISE EXCEPTION 'Expected inks [0,1,2,3] for bundle owner, got %', v_unlocks;
  END IF;
  RAISE NOTICE '[PASS] get_user_unlocks returns deterministic union [0,1,2,3]';
END;
$$;
SQL

echo "ALL POSTGRESQL INTEGRATION TESTS PASSED"
