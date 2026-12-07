"""desktop.py, the latest release: what promote, undo and prune decide, on made-up
releases and package versions, without registries or GitHub."""

import pytest

import desktop

RELEASES = [
    {"tagName": "202611190300", "name": "202611190300", "isDraft": True, "isLatest": False},
    {"tagName": "202611180300", "name": "202611180300", "isDraft": True, "isLatest": False},
    {"tagName": "202611120300", "name": "202611120300", "isDraft": False, "isLatest": True},
    {"tagName": "202611100300", "name": "202611100300 (withdrawn)", "isDraft": False, "isLatest": False},
    {"tagName": "202611090300", "name": "202611090300", "isDraft": False, "isLatest": False},
]


def test_the_newest_draft_is_the_candidate_to_release():
    assert desktop.draft_version(RELEASES) == "202611190300"
    assert desktop.draft_version([r for r in RELEASES if not r["isDraft"]]) is None


def test_undo_goes_back_past_withdrawn_releases():
    assert desktop.latest_release(RELEASES) == "202611120300"
    assert desktop.previous_release(RELEASES, "202611120300") == "202611090300"
    assert desktop.previous_release(RELEASES, "202611090300") is None


VERSIONS = [
    {"id": 1, "name": "sha256:new", "tags": ["latest", "202611120300"]},
    {"id": 2, "name": "sha256:new-src", "tags": ["202611120300-sources"]},
    {"id": 3, "name": "sha256:prev", "tags": ["202611051112", "candidate"]},
    {"id": 4, "name": "sha256:prev-src", "tags": ["202611051112-sources"]},
    {"id": 5, "name": "sha256:old", "tags": ["202611031907"]},
    {"id": 6, "name": "sha256:loose", "tags": []},
    {"id": 7, "name": "sha256:child", "tags": []},
    {"id": 8, "name": "sha256:sig", "tags": ["sha256-new.sig"]},
]
KEEP = ["latest", "202611120300", "202611120300-sources", "202611051112", "202611051112-sources", "sha256-new.sig"]


def test_prune_keeps_the_tagged_versions_and_deletes_the_rest_untagged_too():
    deleted = desktop.to_delete(VERSIONS, KEEP, lambda digest: [])
    assert [v["id"] for v in deleted] == [5, 6, 7]


def test_prune_keeps_what_a_kept_index_refers_to():
    deleted = desktop.to_delete(VERSIONS, KEEP, lambda digest: ["sha256:child"] if digest == "sha256:new" else [])
    assert [v["id"] for v in deleted] == [5, 6]


def test_prune_refuses_when_a_tag_to_keep_is_missing():
    with pytest.raises(ValueError, match="202611120300-sources"):
        desktop.to_delete([v for v in VERSIONS if v["id"] != 2], KEEP, lambda digest: [])
