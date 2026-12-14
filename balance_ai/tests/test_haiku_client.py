"""Exercise response handling without network calls or credentials."""

from types import SimpleNamespace
from unittest.mock import patch

import pytest

from haiku_client import HaikuClient


@pytest.fixture
def analyze(monkeypatch):
    monkeypatch.setenv("ANTHROPIC_API_KEY", "test")
    with (
        patch("haiku_client.Anthropic") as sdk,
        patch("haiku_client.build_analysis_prompt", return_value="test"),
    ):
        client = HaikuClient()

        def run(*blocks):
            sdk.return_value.messages.create.return_value.content = blocks
            return client.analyze({}, {}, {}, "test")

        yield run


def test_non_text_and_split_content(analyze):
    result = analyze(
        SimpleNamespace(type="thinking"),
        SimpleNamespace(type="text", text='```json\n{"changes":'),
        SimpleNamespace(type="text", text=" {}}\n```"),
    )
    assert result == {"changes": {}}


@pytest.mark.parametrize(
    "blocks",
    [
        (),
        (SimpleNamespace(type="tool_use"),),
        (SimpleNamespace(type="text", text="[]"),),
        (SimpleNamespace(type="text", text="oops"),),
    ],
)
def test_unusable_response_is_safe(analyze, blocks):
    result = analyze(*blocks)
    assert result["error"]
    assert result["changes"] == {}
    assert not result["converged"]
