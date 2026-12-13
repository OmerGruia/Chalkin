"""Tests for shared JSON schemas (Draft 2020-12) and party WS protocol."""

from __future__ import annotations

import json
from pathlib import Path

import jsonschema
import pytest

SCHEMAS_DIR = Path(__file__).resolve().parents[2] / "shared-schemas"


@pytest.mark.parametrize(
    "filename",
    [
        "canvas_meta.schema.json",
        "pack_manifest.schema.json",
        "submission_state.schema.json",
        "party_ws_protocol.json",
    ],
)
def test_schemas_are_valid_draft_2020_12(filename: str) -> None:
    schema_path = SCHEMAS_DIR / filename
    assert schema_path.exists()
    schema = json.loads(schema_path.read_text(encoding="utf-8"))
    jsonschema.Draft202012Validator.check_schema(schema)


def test_party_ws_protocol_messages() -> None:
    schema = json.loads(
        (SCHEMAS_DIR / "party_ws_protocol.json").read_text(encoding="utf-8")
    )
    validator = jsonschema.Draft202012Validator(schema)

    validator.validate(
        {
            "type": "room.configure",
            "payload": {"modifiers": ["limited_4_palette", "speed_60s"], "extra": 1},
        }
    )
    with pytest.raises(jsonschema.ValidationError):
        validator.validate(
            {
                "type": "room.configure",
                "payload": {
                    "modifiers": ["limited_4_palette", "speed_60s", "no_undo"]
                },
            }
        )

    validator.validate(
        {
            "type": "room.state",
            "payload": {
                "phase": "painting",
                "phase_ends_at_ms": 1700000060000,
                "modifiers": ["mystery_ink"],
                "modifier_state": {"ink_hidden": True},
                "active_matchup": {"matchup_id": "m_1"},
            },
        }
    )

    validator.validate(
        {"type": "vote.cast", "payload": {"matchup_id": "m_1", "choice": "left"}}
    )
    with pytest.raises(jsonschema.ValidationError):
        validator.validate(
            {"type": "vote.cast", "payload": {"matchup_id": "m_1", "choice": "up"}}
        )
