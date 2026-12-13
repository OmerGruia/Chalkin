"""Verification tests for Phase 4: Supabase Backend, Edge Functions, Seed Queue, and Godot Client."""

from __future__ import annotations

import json
import re
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SUPABASE_DIR = REPO_ROOT / "backend-supabase" / "supabase"
MIGRATION_SQL = SUPABASE_DIR / "migrations" / "0001_initial_schema.sql"
SEED_SQL = SUPABASE_DIR / "seed_daily_queue.sql"
FUNCTIONS_DIR = SUPABASE_DIR / "functions"
CLIENT_GODOT = REPO_ROOT / "client-godot"


def test_initial_schema_tables_rls_and_rpcs() -> None:
    assert MIGRATION_SQL.is_file(), f"Missing {MIGRATION_SQL}"
    sql = MIGRATION_SQL.read_text(encoding="utf-8")

    expected_tables = [
        "profiles",
        "packs",
        "storekit_sku_packs",
        "user_entitlements",
        "single_player_saves",
        "daily_battle_queue",
        "daily_battles",
        "battle_submissions",
        "daily_voter_progress",
        "weekly_streak_claims",
        "vote_tickets",
        "pairwise_votes",
    ]
    for tbl in expected_tables:
        assert re.search(rf"CREATE TABLE IF NOT EXISTS public\.{tbl}\b", sql), f"Missing table: {tbl}"
        assert re.search(rf"ALTER TABLE public\.{tbl} ENABLE ROW LEVEL SECURITY;", sql), (
            f"Missing RLS enable for: {tbl}"
        )

    assert "REVOKE UPDATE ON public.profiles FROM authenticated, anon;" in sql
    assert "GRANT UPDATE (display_name, avatar_color, active_frame) ON public.profiles TO authenticated;" in sql
    assert sql.count("65536") >= 2, "Expected <= 65536 byte CHECK constraints on state_json"

    for fn in [
        "handle_new_user",
        "get_user_unlocks",
        "daily_rollover",
        "record_pairwise_vote",
        "get_daily_leaderboard",
        "get_my_daily_status",
        "get_submission_state",
        "grant_storekit_entitlement",
    ]:
        assert re.search(rf"CREATE OR REPLACE FUNCTION public\.{fn}\b", sql), f"Missing RPC/fn: {fn}"

    assert "< 800" in sql
    assert "FOR UPDATE" in sql
    assert "weekly_streak_claims" in sql
    assert "status IS DISTINCT FROM 'closed'" in sql or "status = 'closed'" in sql
    assert "pg_cron" in sql

    # Balanced $$ dollar-quoted blocks and parentheses (outside single-quoted strings/comments)
    assert sql.count("$$") % 2 == 0, "Unbalanced $$ dollar-quote blocks in SQL"
    stripped = re.sub(r"--[^\n]*", "", sql)
    stripped = re.sub(r"'(?:''|[^'])*'", "''", stripped)
    assert stripped.count("(") == stripped.count(")"), "Unbalanced parentheses in SQL"


def test_seed_daily_queue_sql_has_30_valid_entries() -> None:
    assert SEED_SQL.is_file(), f"Missing {SEED_SQL}"
    sql = SEED_SQL.read_text(encoding="utf-8")

    assert "INSERT INTO public.packs" in sql
    assert "starter_conservatory" in sql
    assert "INSERT INTO public.storekit_sku_packs" in sql

    matches = re.findall(
        r"INSERT INTO public\.daily_battle_queue\s*\(.*?\)\s*VALUES\s*\((.*?)\)\s*ON CONFLICT",
        sql,
        flags=re.DOTALL,
    )
    assert len(matches) == 30, f"Expected 30 daily_battle_queue rows, found {len(matches)}"

    # Extract each seed_submissions JSON array literal and validate <= 64 KB per seed
    seed_literals = re.findall(r"'(\[\{.*?\}\])'::jsonb", sql, flags=re.DOTALL)
    assert len(seed_literals) == 30, f"Expected 30 seed_submissions JSON payloads, found {len(seed_literals)}"
    for raw in seed_literals:
        parsed = json.loads(raw.replace("''", "'"))
        assert isinstance(parsed, list) and len(parsed) >= 3
        for item in parsed:
            encoded_len = len(json.dumps(item, separators=(",", ":")).encode("utf-8"))
            assert encoded_len <= 65536, f"Seed submission exceeded 65536 bytes: {encoded_len}"


def test_edge_functions_and_shared_helpers_exist() -> None:
    shared_files = ["cors.ts", "supabase.ts", "r2_signer.ts"]
    for sf in shared_files:
        p = FUNCTIONS_DIR / "_shared" / sf
        assert p.is_file(), f"Missing shared helper: {p}"
        assert len(p.read_text(encoding="utf-8").strip()) > 0

    edge_fns = [
        ("daily-submit", ["battle_submissions", "65536", "0.5"]),
        ("daily-vote-pair", ["vote_tickets", "pairwise_votes", "left_state", "right_state"]),
        ("daily-cast-vote", ["record_pairwise_vote"]),
        ("get-pack-urls", ["daily_battles", "createR2PresignedGetUrl"]),
        ("verify-storekit", ["grant_storekit_entitlement", "STOREKIT_DEV_MODE"]),
    ]
    for fn_name, markers in edge_fns:
        p = FUNCTIONS_DIR / fn_name / "index.ts"
        assert p.is_file(), f"Missing edge function: {p}"
        src = p.read_text(encoding="utf-8")
        assert "Deno.serve" in src, f"Missing Deno.serve in {p}"
        for m in markers:
            assert m in src, f"Missing marker '{m}' in {p}"


def test_godot_phase4_files_static_checks() -> None:
    project_godot = (CLIENT_GODOT / "project.godot").read_text(encoding="utf-8")
    assert 'NetworkClient="*res://autoload/network_client.gd"' in project_godot

    gd_files = [
        CLIENT_GODOT / "autoload" / "network_client.gd",
        CLIENT_GODOT / "autoload" / "game_state.gd",
        CLIENT_GODOT / "scenes" / "daily_battle" / "daily_battle.gd",
        CLIENT_GODOT / "scenes" / "canvas" / "canvas_controller.gd",
        CLIENT_GODOT / "scenes" / "main.gd",
    ]
    for p in gd_files:
        assert p.is_file(), f"Missing Godot script: {p}"
        src = p.read_text(encoding="utf-8")
        assert 'globalize_path("res://' not in src, f"Forbidden globalize_path('res://') in {p}"
        # Balanced braces/brackets/parens outside strings and comments
        cleaned = re.sub(r'"(?:\\.|[^"\\])*"', '""', src)
        cleaned = re.sub(r"#[^\n]*", "", cleaned)
        assert cleaned.count("(") == cleaned.count(")"), f"Unbalanced () in {p}"
        assert cleaned.count("{") == cleaned.count("}"), f"Unbalanced {{}} in {p}"
        assert cleaned.count("[") == cleaned.count("]"), f"Unbalanced [] in {p}"

    daily_tscn = CLIENT_GODOT / "scenes" / "daily_battle" / "daily_battle.tscn"
    assert daily_tscn.is_file(), f"Missing {daily_tscn}"
    tscn_src = daily_tscn.read_text(encoding="utf-8")
    assert 'script = ExtResource("1_daily")' in tscn_src
    assert "PickLeftButton" in tscn_src and "PickRightButton" in tscn_src

    daily_gd = (CLIENT_GODOT / "scenes" / "daily_battle" / "daily_battle.gd").read_text(encoding="utf-8")
    assert "func _exit_tree()" in daily_gd
    assert "GameState.theme_changed.disconnect" in daily_gd
    assert "NetworkClient.stamps_updated.disconnect" in daily_gd
    assert "0.85" in daily_gd
