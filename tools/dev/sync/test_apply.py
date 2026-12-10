"""tools/dev/sync/apply.py's choices, on trees in a folder: which features
changed, which units they refresh, and which features follow them."""

import os

import apply


def feature(tmp_path, name, files, requires=()):
    folder = tmp_path / "tree" / name
    folder.mkdir(parents=True)
    for path, text in files.items():
        (folder / path).parent.mkdir(parents=True, exist_ok=True)
        (folder / path).write_text(text)
    (folder / "requires").write_text("".join(f"{r}\n" for r in requires))
    return folder


def test_a_feature_differs_by_a_files_content_a_new_file_or_a_link(tmp_path):
    root = tmp_path / "root"
    (root / "usr/share").mkdir(parents=True)
    (root / "usr/share/a.qml").write_text("Item {}")
    tree = feature(tmp_path, "shell", {"usr/share/a.qml": "Item {}"})
    assert not apply.differs(tree, root)
    (tree / "usr/share/a.qml").write_text("Rectangle {}")
    assert apply.differs(tree, root)
    (tree / "usr/share/a.qml").write_text("Item {}")
    os.symlink("a.qml", tree / "usr/share/b.qml")
    assert apply.differs(tree, root)
    os.symlink("a.qml", root / "usr/share/b.qml")
    assert not apply.differs(tree, root)


def test_the_images_os_release_never_counts(tmp_path):
    root = tmp_path / "root"
    tree = feature(tmp_path, "identity", {"usr/lib/os-release": "ID=shapebit\n"})
    root.mkdir()
    assert not apply.differs(tree, root)


def test_a_features_units_are_its_own_and_those_it_extends_templates_matching_instances(tmp_path):
    tree = feature(tmp_path, "speech", {"usr/lib/systemd/user/shapebit-speech-model.service": "",
                                        "usr/lib/systemd/user/speech@.service": "",
                                        "usr/lib/systemd/system/sddm.service.d/10-a.conf": ""})
    assert apply.units(tree, "user", "service") == ["shapebit-speech-model.service", "speech@*.service"]
    assert apply.units(tree, "system", "service.d") == ["sddm.service"]
    assert apply.units(tree, "system", "service") == []


def test_the_features_that_require_a_changed_one_are_refreshed_too(tmp_path):
    feature(tmp_path, "themes", {})
    feature(tmp_path, "shell", {}, requires=["themes", "language"])
    feature(tmp_path, "clock", {}, requires=["shell"])
    assert apply.to_refresh(tmp_path / "tree", ["themes"]) == ["themes", "shell"]


def test_the_simulator_runs_the_user_units_reload_commands(tmp_path):
    tree = feature(tmp_path, "shell", {
        "usr/lib/systemd/user/shapebit-shell.service": "[Service]\nExecStart=qs\nExecReload=-qs ipc call shell reload\n",
        "usr/lib/systemd/user/foot.service.d/10-a.conf": "[Service]\nExecReload=+kill -USR1 $MAINPID\n"})
    assert apply.reload_commands(tree) == ["kill -USR1 $MAINPID", "qs ipc call shell reload"]


def test_only_people_with_a_running_service_manager_are_refreshed():
    users = "971 sddm no active\n1000 anna no active\n60194 dev no closing\n"
    managers = ["user@971.service", "user@1000.service"]
    assert apply.people(users, managers) == ["anna"]
