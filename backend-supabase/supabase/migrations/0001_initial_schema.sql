-- Chalkin Phase 4: Initial Supabase Schema, RLS, RPCs & pg_cron
-- Safe to run on PostgreSQL 15+ / Supabase

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ============================================================================
-- 1. TABLES (12 tables)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    display_name TEXT NOT NULL DEFAULT 'Botanist',
    avatar_color TEXT NOT NULL DEFAULT '#3D5A80',
    palette_stamps INT NOT NULL DEFAULT 0 CHECK (palette_stamps >= 0),
    unlocked_badges TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    active_frame TEXT NOT NULL DEFAULT 'default',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.packs (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    is_free BOOLEAN NOT NULL DEFAULT false,
    r2_prefix TEXT NOT NULL,
    unlocked_ink_textures INT[] NOT NULL DEFAULT ARRAY[0, 1],
    unlocked_swatches JSONB NOT NULL DEFAULT '[]'::jsonb,
    version INT NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS public.storekit_sku_packs (
    apple_sku TEXT NOT NULL,
    pack_id TEXT NOT NULL REFERENCES public.packs(id) ON DELETE CASCADE,
    bonus_badge TEXT,
    PRIMARY KEY (apple_sku, pack_id)
);

CREATE TABLE IF NOT EXISTS public.user_entitlements (
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    pack_id TEXT NOT NULL REFERENCES public.packs(id) ON DELETE CASCADE,
    source TEXT NOT NULL CHECK (source IN ('free', 'storekit', 'promo', 'admin')),
    original_transaction_id TEXT,
    granted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, pack_id),
    CONSTRAINT chk_storekit_tx_id CHECK (source <> 'storekit' OR original_transaction_id IS NOT NULL),
    CONSTRAINT uq_storekit_tx_pack UNIQUE (original_transaction_id, pack_id)
);

CREATE TABLE IF NOT EXISTS public.single_player_saves (
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    canvas_id TEXT NOT NULL,
    mode TEXT NOT NULL CHECK (mode IN ('paint_by_number', 'free_expression')),
    percent_complete REAL NOT NULL DEFAULT 0.0 CHECK (percent_complete >= 0.0 AND percent_complete <= 1.0),
    state_json JSONB NOT NULL CHECK (octet_length(state_json::text) <= 65536),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, canvas_id, mode)
);

CREATE TABLE IF NOT EXISTS public.daily_battle_queue (
    scheduled_date DATE PRIMARY KEY,
    canvas_id TEXT NOT NULL,
    pack_id TEXT NOT NULL REFERENCES public.packs(id) ON DELETE RESTRICT,
    region_count INT NOT NULL CHECK (region_count > 0),
    theme_prompt TEXT NOT NULL,
    theme_category TEXT NOT NULL CHECK (theme_category IN ('Mood', 'Story', 'Surreal', 'Restricted')),
    seed_submissions JSONB NOT NULL DEFAULT '[]'::jsonb
);

CREATE TABLE IF NOT EXISTS public.daily_battles (
    battle_date DATE PRIMARY KEY,
    canvas_id TEXT NOT NULL,
    pack_id TEXT NOT NULL REFERENCES public.packs(id) ON DELETE RESTRICT,
    region_count INT NOT NULL CHECK (region_count > 0),
    theme_prompt TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_daily_battles_canvas ON public.daily_battles (canvas_id);

CREATE TABLE IF NOT EXISTS public.battle_submissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    battle_date DATE NOT NULL REFERENCES public.daily_battles(battle_date) ON DELETE CASCADE,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    is_seed BOOLEAN NOT NULL DEFAULT false,
    seed_index INT,
    state_json JSONB NOT NULL CHECK (octet_length(state_json::text) <= 65536),
    elo_rating DOUBLE PRECISION NOT NULL DEFAULT 1200.0,
    matches_played INT NOT NULL DEFAULT 0 CHECK (matches_played >= 0),
    wins INT NOT NULL DEFAULT 0 CHECK (wins >= 0),
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_seed_user_exclusion CHECK (
        (is_seed = true AND user_id IS NULL AND seed_index IS NOT NULL)
        OR
        (is_seed = false AND user_id IS NOT NULL AND seed_index IS NULL)
    ),
    CONSTRAINT uq_battle_user UNIQUE (battle_date, user_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_seed_unique
    ON public.battle_submissions (battle_date, seed_index)
    WHERE is_seed = true;

CREATE INDEX IF NOT EXISTS idx_submissions_battle_elo
    ON public.battle_submissions (battle_date, elo_rating DESC);

CREATE INDEX IF NOT EXISTS idx_submissions_battle_matches
    ON public.battle_submissions (battle_date, matches_played ASC);

CREATE TABLE IF NOT EXISTS public.daily_voter_progress (
    battle_date DATE NOT NULL REFERENCES public.daily_battles(battle_date) ON DELETE CASCADE,
    voter_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    votes_cast INT NOT NULL DEFAULT 0 CHECK (votes_cast >= 0),
    reward_claimed BOOLEAN NOT NULL DEFAULT false,
    PRIMARY KEY (battle_date, voter_id)
);

CREATE TABLE IF NOT EXISTS public.weekly_streak_claims (
    voter_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    week_start_date DATE NOT NULL,
    claimed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (voter_id, week_start_date)
);

CREATE TABLE IF NOT EXISTS public.vote_tickets (
    ticket_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    battle_date DATE NOT NULL REFERENCES public.daily_battles(battle_date) ON DELETE CASCADE,
    voter_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    submission_a UUID NOT NULL REFERENCES public.battle_submissions(id) ON DELETE CASCADE,
    submission_b UUID NOT NULL REFERENCES public.battle_submissions(id) ON DELETE CASCADE,
    left_is_a BOOLEAN NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL DEFAULT now() + interval '15 minutes',
    used_at TIMESTAMPTZ,
    CONSTRAINT chk_ticket_order CHECK (submission_a < submission_b)
);

CREATE INDEX IF NOT EXISTS idx_vote_tickets_voter_battle
    ON public.vote_tickets (voter_id, battle_date, expires_at);

CREATE TABLE IF NOT EXISTS public.pairwise_votes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    battle_date DATE NOT NULL REFERENCES public.daily_battles(battle_date) ON DELETE CASCADE,
    voter_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    submission_a UUID NOT NULL REFERENCES public.battle_submissions(id) ON DELETE CASCADE,
    submission_b UUID NOT NULL REFERENCES public.battle_submissions(id) ON DELETE CASCADE,
    winner_id UUID NOT NULL,
    decision_ms INT NOT NULL CHECK (decision_ms >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_pairwise_order CHECK (submission_a < submission_b),
    CONSTRAINT chk_winner_in_pair CHECK (winner_id IN (submission_a, submission_b)),
    CONSTRAINT uq_pairwise_voter_pair UNIQUE (battle_date, voter_id, submission_a, submission_b)
);

-- ============================================================================
-- 2. TRIGGER: handle_new_user()
-- ============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.profiles (id)
    VALUES (NEW.id)
    ON CONFLICT (id) DO NOTHING;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- 3. COLUMN-LEVEL PRIVILEGES & ROW LEVEL SECURITY (RLS)
-- ============================================================================

REVOKE UPDATE ON public.profiles FROM authenticated, anon;
GRANT UPDATE (display_name, avatar_color, active_frame) ON public.profiles TO authenticated;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.packs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.storekit_sku_packs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_entitlements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.single_player_saves ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.daily_battle_queue ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.daily_battles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.battle_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.daily_voter_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weekly_streak_claims ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vote_tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pairwise_votes ENABLE ROW LEVEL SECURITY;

-- Policies
DROP POLICY IF EXISTS profiles_own_read ON public.profiles;
CREATE POLICY profiles_own_read ON public.profiles
    FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS profiles_own_update ON public.profiles;
CREATE POLICY profiles_own_update ON public.profiles
    FOR UPDATE USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS packs_public_read ON public.packs;
CREATE POLICY packs_public_read ON public.packs
    FOR SELECT USING (true);

DROP POLICY IF EXISTS entitlements_own_read ON public.user_entitlements;
CREATE POLICY entitlements_own_read ON public.user_entitlements
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS saves_own_all ON public.single_player_saves;
CREATE POLICY saves_own_all ON public.single_player_saves
    FOR ALL USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS daily_battles_public_read ON public.daily_battles;
CREATE POLICY daily_battles_public_read ON public.daily_battles
    FOR SELECT USING (true);

DROP POLICY IF EXISTS submissions_own_read ON public.battle_submissions;
CREATE POLICY submissions_own_read ON public.battle_submissions
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS voter_progress_own_read ON public.daily_voter_progress;
CREATE POLICY voter_progress_own_read ON public.daily_voter_progress
    FOR SELECT USING (auth.uid() = voter_id);

DROP POLICY IF EXISTS weekly_streak_own_read ON public.weekly_streak_claims;
CREATE POLICY weekly_streak_own_read ON public.weekly_streak_claims
    FOR SELECT USING (auth.uid() = voter_id);

-- ============================================================================
-- 4. SQL RPCs (SECURITY DEFINER SET search_path = public)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.get_user_unlocks()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_stamps INT := 0;
    v_badges TEXT[] := ARRAY[]::TEXT[];
    v_inks INT[] := ARRAY[0, 1];
    v_swatches JSONB := '[]'::jsonb;
    v_pack RECORD;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    SELECT palette_stamps, unlocked_badges
    INTO v_stamps, v_badges
    FROM public.profiles
    WHERE id = v_uid;

    v_stamps := COALESCE(v_stamps, 0);
    v_badges := COALESCE(v_badges, ARRAY[]::TEXT[]);

    IF v_stamps >= 15 AND NOT (2 = ANY(v_inks)) THEN
        v_inks := array_append(v_inks, 2);
    END IF;
    IF v_stamps >= 30 AND NOT (3 = ANY(v_inks)) THEN
        v_inks := array_append(v_inks, 3);
    END IF;

    FOR v_pack IN
        SELECT p.unlocked_ink_textures, p.unlocked_swatches
        FROM public.packs p
        WHERE p.is_free = true
           OR EXISTS (
               SELECT 1 FROM public.user_entitlements ue
               WHERE ue.user_id = v_uid AND ue.pack_id = p.id
           )
    LOOP
        IF v_pack.unlocked_ink_textures IS NOT NULL THEN
            SELECT ARRAY(
                SELECT DISTINCT x
                FROM unnest(v_inks || v_pack.unlocked_ink_textures) AS x
                ORDER BY x
            ) INTO v_inks;
        END IF;
        IF v_pack.unlocked_swatches IS NOT NULL AND jsonb_typeof(v_pack.unlocked_swatches) = 'array' THEN
            v_swatches := v_swatches || v_pack.unlocked_swatches;
        END IF;
    END LOOP;

    RETURN jsonb_build_object(
        'palette_stamps', v_stamps,
        'unlocked_badges', to_jsonb(v_badges),
        'unlocked_ink_textures', to_jsonb(v_inks),
        'unlocked_swatches', v_swatches
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.daily_rollover(
    p_today DATE DEFAULT (now() AT TIME ZONE 'utc')::date
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_closed_count INT := 0;
    v_queue RECORD;
    v_seed JSONB;
    v_idx INT := 0;
    v_seeds_inserted INT := 0;
BEGIN
    UPDATE public.daily_battles
    SET status = 'closed'
    WHERE battle_date < p_today
      AND status = 'open';
    GET DIAGNOSTICS v_closed_count = ROW_COUNT;

    SELECT *
    INTO v_queue
    FROM public.daily_battle_queue
    WHERE scheduled_date = p_today;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'today', p_today,
            'closed_battles', v_closed_count,
            'activated', false
        );
    END IF;

    INSERT INTO public.daily_battles (
        battle_date, canvas_id, pack_id, region_count, theme_prompt, status
    )
    VALUES (
        p_today, v_queue.canvas_id, v_queue.pack_id, v_queue.region_count, v_queue.theme_prompt, 'open'
    )
    ON CONFLICT (battle_date) DO NOTHING;

    IF jsonb_typeof(v_queue.seed_submissions) = 'array' THEN
        v_idx := 0;
        FOR v_seed IN SELECT * FROM jsonb_array_elements(v_queue.seed_submissions)
        LOOP
            INSERT INTO public.battle_submissions (
                battle_date, user_id, is_seed, seed_index, state_json
            )
            VALUES (
                p_today, NULL, true, v_idx, v_seed
            )
            ON CONFLICT (battle_date, seed_index) WHERE is_seed = true DO NOTHING;

            IF FOUND THEN
                v_seeds_inserted := v_seeds_inserted + 1;
            END IF;
            v_idx := v_idx + 1;
        END LOOP;
    END IF;

    RETURN jsonb_build_object(
        'today', p_today,
        'closed_battles', v_closed_count,
        'activated', true,
        'seeds_inserted', v_seeds_inserted
    );
END;
$$;

-- Schedule daily_rollover at 00:00 UTC if pg_cron is installed
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
        PERFORM cron.schedule(
            'chalkin_daily_rollover',
            '0 0 * * *',
            'SELECT public.daily_rollover();'
        );
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.record_pairwise_vote(
    p_ticket_id UUID,
    p_choice TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_ticket RECORD;
    v_battle_status TEXT;
    v_decision_ms INT;
    v_winner_id UUID;
    v_sub_a RECORD;
    v_sub_b RECORD;
    v_expected_a DOUBLE PRECISION;
    v_expected_b DOUBLE PRECISION;
    v_score_a DOUBLE PRECISION;
    v_score_b DOUBLE PRECISION;
    v_k_a DOUBLE PRECISION;
    v_k_b DOUBLE PRECISION;
    v_total_subs INT;
    v_available_pairs INT;
    v_target_votes INT;
    v_votes_cast INT;
    v_reward_claimed BOOLEAN;
    v_stamp_awarded INT := 0;
    v_week_start DATE;
    v_week_days INT;
    v_streak_bonus INT := 0;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_choice NOT IN ('left', 'right') THEN
        RAISE EXCEPTION 'Invalid choice: must be left or right';
    END IF;

    -- 1. Atomically burn ticket
    UPDATE public.vote_tickets
    SET used_at = now()
    WHERE ticket_id = p_ticket_id
      AND voter_id = v_uid
      AND used_at IS NULL
      AND expires_at > now()
    RETURNING * INTO v_ticket;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('accepted', false, 'reason', 'invalid_or_expired_ticket');
    END IF;

    SELECT status INTO v_battle_status
    FROM public.daily_battles
    WHERE battle_date = v_ticket.battle_date;

    IF v_battle_status IS DISTINCT FROM 'open' THEN
        RETURN jsonb_build_object('accepted', false, 'reason', 'battle_closed');
    END IF;

    -- 2. Server-side anti-spam timing check (< 800ms burns ticket with zero side effects)
    v_decision_ms := GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_ticket.used_at - v_ticket.issued_at)) * 1000)::INT);
    IF v_decision_ms < 800 THEN
        RETURN jsonb_build_object(
            'accepted', false,
            'reason', 'too_fast',
            'decision_ms', v_decision_ms
        );
    END IF;

    -- 3. Resolve winner_id
    IF (p_choice = 'left') = v_ticket.left_is_a THEN
        v_winner_id := v_ticket.submission_a;
    ELSE
        v_winner_id := v_ticket.submission_b;
    END IF;

    -- Lock both submissions in deterministic UUID order (submission_a < submission_b)
    SELECT * INTO v_sub_a FROM public.battle_submissions WHERE id = v_ticket.submission_a FOR UPDATE;
    SELECT * INTO v_sub_b FROM public.battle_submissions WHERE id = v_ticket.submission_b FOR UPDATE;

    -- Insert pairwise vote (idempotent per voter+pair)
    INSERT INTO public.pairwise_votes (
        battle_date, voter_id, submission_a, submission_b, winner_id, decision_ms
    )
    VALUES (
        v_ticket.battle_date, v_uid, v_ticket.submission_a, v_ticket.submission_b, v_winner_id, v_decision_ms
    )
    ON CONFLICT (battle_date, voter_id, submission_a, submission_b) DO NOTHING;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('accepted', false, 'reason', 'duplicate_pair');
    END IF;

    -- Update Elo ratings
    v_expected_a := 1.0 / (1.0 + power(10.0, (v_sub_b.elo_rating - v_sub_a.elo_rating) / 400.0));
    v_expected_b := 1.0 - v_expected_a;

    v_score_a := CASE WHEN v_winner_id = v_sub_a.id THEN 1.0 ELSE 0.0 END;
    v_score_b := 1.0 - v_score_a;

    v_k_a := CASE WHEN v_sub_a.matches_played < 15 THEN 32.0 ELSE 16.0 END;
    v_k_b := CASE WHEN v_sub_b.matches_played < 15 THEN 32.0 ELSE 16.0 END;

    UPDATE public.battle_submissions
    SET elo_rating = elo_rating + v_k_a * (v_score_a - v_expected_a),
        matches_played = matches_played + 1,
        wins = wins + CASE WHEN v_winner_id = v_sub_a.id THEN 1 ELSE 0 END
    WHERE id = v_sub_a.id;

    UPDATE public.battle_submissions
    SET elo_rating = elo_rating + v_k_b * (v_score_b - v_expected_b),
        matches_played = matches_played + 1,
        wins = wins + CASE WHEN v_winner_id = v_sub_b.id THEN 1 ELSE 0 END
    WHERE id = v_sub_b.id;

    -- Increment voter progress
    INSERT INTO public.daily_voter_progress (battle_date, voter_id, votes_cast, reward_claimed)
    VALUES (v_ticket.battle_date, v_uid, 1, false)
    ON CONFLICT (battle_date, voter_id)
    DO UPDATE SET votes_cast = public.daily_voter_progress.votes_cast + 1
    RETURNING votes_cast, reward_claimed INTO v_votes_cast, v_reward_claimed;

    -- Determine available pairs for this voter (excluding own submission)
    SELECT COUNT(*) INTO v_total_subs
    FROM public.battle_submissions
    WHERE battle_date = v_ticket.battle_date
      AND (user_id IS NULL OR user_id <> v_uid);

    v_available_pairs := GREATEST(1, (v_total_subs * GREATEST(0, v_total_subs - 1)) / 2);
    v_target_votes := LEAST(5, v_available_pairs);

    IF NOT v_reward_claimed AND v_votes_cast >= v_target_votes THEN
        UPDATE public.daily_voter_progress
        SET reward_claimed = true
        WHERE battle_date = v_ticket.battle_date AND voter_id = v_uid AND reward_claimed = false;

        IF FOUND THEN
            v_stamp_awarded := 1;
            UPDATE public.profiles
            SET palette_stamps = palette_stamps + 1
            WHERE id = v_uid;

            -- Weekly streak check: Mon-Sun UTC week
            v_week_start := date_trunc('week', v_ticket.battle_date::timestamp)::date;
            SELECT COUNT(*) INTO v_week_days
            FROM public.daily_voter_progress
            WHERE voter_id = v_uid
              AND reward_claimed = true
              AND battle_date >= v_week_start
              AND battle_date < (v_week_start + INTERVAL '7 days')::date;

            IF v_week_days >= 3 THEN
                INSERT INTO public.weekly_streak_claims (voter_id, week_start_date)
                VALUES (v_uid, v_week_start)
                ON CONFLICT (voter_id, week_start_date) DO NOTHING;

                IF FOUND THEN
                    v_streak_bonus := 2;
                    UPDATE public.profiles
                    SET palette_stamps = palette_stamps + 2
                    WHERE id = v_uid;
                END IF;
            END IF;
        END IF;
    END IF;

    RETURN jsonb_build_object(
        'accepted', true,
        'decision_ms', v_decision_ms,
        'votes_cast', v_votes_cast,
        'target_votes', v_target_votes,
        'reward_claimed', (v_reward_claimed OR v_stamp_awarded > 0),
        'stamps_awarded', v_stamp_awarded + v_streak_bonus,
        'weekly_streak_bonus', v_streak_bonus
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_daily_leaderboard(
    p_battle_date DATE,
    p_limit INT DEFAULT 50
)
RETURNS TABLE (
    rank BIGINT,
    submission_id UUID,
    display_name TEXT,
    avatar_color TEXT,
    elo_rating DOUBLE PRECISION,
    wins INT,
    matches_played INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_status TEXT;
BEGIN
    SELECT status INTO v_status
    FROM public.daily_battles
    WHERE battle_date = p_battle_date;

    IF v_status IS DISTINCT FROM 'closed' THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT
        ROW_NUMBER() OVER (ORDER BY bs.elo_rating DESC, bs.wins DESC, bs.submitted_at ASC) AS rank,
        bs.id AS submission_id,
        COALESCE(p.display_name, 'Botanist') AS display_name,
        COALESCE(p.avatar_color, '#3D5A80') AS avatar_color,
        bs.elo_rating,
        bs.wins,
        bs.matches_played
    FROM public.battle_submissions bs
    JOIN public.profiles p ON p.id = bs.user_id
    WHERE bs.battle_date = p_battle_date
      AND bs.is_seed = false
    ORDER BY bs.elo_rating DESC, bs.wins DESC, bs.submitted_at ASC
    LIMIT GREATEST(1, LEAST(p_limit, 200));
END;
$$;

CREATE OR REPLACE FUNCTION public.get_my_daily_status(
    p_battle_date DATE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_sub RECORD;
    v_rank BIGINT := NULL;
    v_votes_cast INT := 0;
    v_reward_claimed BOOLEAN := false;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    SELECT id, elo_rating, matches_played, wins
    INTO v_sub
    FROM public.battle_submissions
    WHERE battle_date = p_battle_date
      AND user_id = v_uid
      AND is_seed = false;

    IF FOUND THEN
        SELECT COUNT(*) + 1 INTO v_rank
        FROM public.battle_submissions
        WHERE battle_date = p_battle_date
          AND is_seed = false
          AND elo_rating > v_sub.elo_rating;
    END IF;

    SELECT votes_cast, reward_claimed
    INTO v_votes_cast, v_reward_claimed
    FROM public.daily_voter_progress
    WHERE battle_date = p_battle_date
      AND voter_id = v_uid;

    RETURN jsonb_build_object(
        'battle_date', p_battle_date,
        'has_submitted', (v_sub.id IS NOT NULL),
        'submission_id', v_sub.id,
        'provisional_rank', v_rank,
        'elo_rating', v_sub.elo_rating,
        'matches_played', COALESCE(v_sub.matches_played, 0),
        'wins', COALESCE(v_sub.wins, 0),
        'votes_cast', COALESCE(v_votes_cast, 0),
        'reward_claimed', COALESCE(v_reward_claimed, false)
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_submission_state(
    p_submission_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_state JSONB;
BEGIN
    SELECT bs.state_json INTO v_state
    FROM public.battle_submissions bs
    JOIN public.daily_battles db ON db.battle_date = bs.battle_date
    WHERE bs.id = p_submission_id
      AND (db.status = 'closed' OR bs.user_id = v_uid);

    RETURN v_state;
END;
$$;

CREATE OR REPLACE FUNCTION public.increment_palette_stamps(
    p_user_id UUID,
    p_delta INT DEFAULT 1
)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_new_stamps INT;
BEGIN
    UPDATE public.profiles
    SET palette_stamps = palette_stamps + p_delta
    WHERE id = p_user_id
    RETURNING palette_stamps INTO v_new_stamps;
    RETURN COALESCE(v_new_stamps, 0);
END;
$$;

CREATE OR REPLACE FUNCTION public.grant_storekit_entitlement(
    p_user_id UUID,
    p_apple_sku TEXT,
    p_original_transaction_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_existing RECORD;
    v_existing_is_anon BOOLEAN := false;
    v_sku_exists BOOLEAN := false;
    v_sku_row RECORD;
    v_anon_owners UUID[] := ARRAY[]::UUID[];
    v_granted_packs TEXT[] := ARRAY[]::TEXT[];
    v_granted_badges TEXT[] := ARRAY[]::TEXT[];
BEGIN
    IF p_user_id IS NULL OR p_apple_sku IS NULL OR p_original_transaction_id IS NULL THEN
        RETURN jsonb_build_object('status', 400, 'error', 'missing_parameters');
    END IF;

    -- Validate SKU exists before mutating any rows
    SELECT EXISTS (
        SELECT 1 FROM public.storekit_sku_packs WHERE apple_sku = p_apple_sku
    ) INTO v_sku_exists;
    IF NOT v_sku_exists THEN
        RETURN jsonb_build_object('status', 404, 'error', 'unknown_apple_sku');
    END IF;

    -- Pass 1: Lock and validate ALL existing owners before deleting anything
    FOR v_existing IN
        SELECT ue.user_id, ue.pack_id
        FROM public.user_entitlements ue
        WHERE ue.original_transaction_id = p_original_transaction_id
        ORDER BY ue.user_id, ue.pack_id
        FOR UPDATE
    LOOP
        IF v_existing.user_id <> p_user_id THEN
            SELECT COALESCE(u.is_anonymous, false)
            INTO v_existing_is_anon
            FROM auth.users u
            WHERE u.id = v_existing.user_id;

            IF NOT v_existing_is_anon THEN
                RETURN jsonb_build_object(
                    'status', 409,
                    'error', 'transaction_owned_by_another_account'
                );
            END IF;

            v_anon_owners := array_append(v_anon_owners, v_existing.user_id);
        END IF;
    END LOOP;

    -- Pass 2: Delete validated anonymous-reinstall entitlements
    IF array_length(v_anon_owners, 1) IS NOT NULL THEN
        DELETE FROM public.user_entitlements
        WHERE original_transaction_id = p_original_transaction_id
          AND user_id = ANY(v_anon_owners);
    END IF;

    -- Pass 3: Grant all packs mapped to this Apple SKU
    BEGIN
        FOR v_sku_row IN
            SELECT pack_id, bonus_badge
            FROM public.storekit_sku_packs
            WHERE apple_sku = p_apple_sku
            ORDER BY pack_id
        LOOP
            INSERT INTO public.user_entitlements (
                user_id, pack_id, source, original_transaction_id
            )
            VALUES (
                p_user_id, v_sku_row.pack_id, 'storekit', p_original_transaction_id
            )
            ON CONFLICT (user_id, pack_id) DO NOTHING;

            v_granted_packs := array_append(v_granted_packs, v_sku_row.pack_id);

            IF v_sku_row.bonus_badge IS NOT NULL AND length(v_sku_row.bonus_badge) > 0 THEN
                UPDATE public.profiles
                SET unlocked_badges = CASE
                    WHEN v_sku_row.bonus_badge = ANY(unlocked_badges) THEN unlocked_badges
                    ELSE array_append(unlocked_badges, v_sku_row.bonus_badge)
                END
                WHERE id = p_user_id;
                v_granted_badges := array_append(v_granted_badges, v_sku_row.bonus_badge);
            END IF;
        END LOOP;
    EXCEPTION WHEN unique_violation THEN
        RETURN jsonb_build_object(
            'status', 409,
            'error', 'transaction_owned_by_another_account'
        );
    END;

    RETURN jsonb_build_object(
        'status', 200,
        'granted_packs', to_jsonb(v_granted_packs),
        'granted_badges', to_jsonb(v_granted_badges)
    );
END;
$$;

-- Restrict internal SECURITY DEFINER functions to service_role only
REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.daily_rollover(DATE) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.daily_rollover(DATE) TO service_role;
REVOKE ALL ON FUNCTION public.increment_palette_stamps(UUID, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.increment_palette_stamps(UUID, INT) TO service_role;
REVOKE ALL ON FUNCTION public.grant_storekit_entitlement(UUID, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.grant_storekit_entitlement(UUID, TEXT, TEXT) TO service_role;
