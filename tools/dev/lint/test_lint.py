"""The QML placements' check: an item's place along x mirrors in a language
written right to left, or says why not."""

import lint


def test_a_fixed_place_along_x_must_mirror_or_say_why_not():
    text = """\
Item {
    x: 10
    x: Mirror.x(label, 10)
    x: (parent.width - width) / 2
    x: select.mirrored ? 10 : select.width - width - 10
    x: LayoutMirroring.enabled ? parent.width - width - 4 : 4
    x: screen.x // the screen's, not mirrored
    // Where the window is on the screen: not mirrored.
    // And more about it.
    x: window.x
    y: 10
}
"""
    assert lint.placements(text) == [2]


def test_a_file_that_says_it_is_not_mirrored_is_not_checked():
    assert lint.placements("// The screen's corner, not mirrored.\nItem {\n    x: 10\n}\n") == []
    assert lint.placements("// A panel.\nItem {\n    x: 10\n}\n") == [3]
