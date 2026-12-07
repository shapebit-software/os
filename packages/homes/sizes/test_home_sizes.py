"""packages/homes/sizes/home-sizes: how much the system keeps, how the signed-in
homes share the rest, how small a home gets as its owner signs out, how much
room a new home has, and when the homes run low."""

import importlib.machinery
import importlib.util

import pytest
from testkit import package_dir

pytestmark = pytest.mark.unit

loader = importlib.machinery.SourceFileLoader("home_sizes", str(package_dir(__file__) / "sizes" / "home-sizes"))
spec = importlib.util.spec_from_loader("home_sizes", loader)
sizes = importlib.util.module_from_spec(spec)
loader.exec_module(sizes)

GIB = sizes.GIB


def home(name, size, usage, floor=GIB // 4):
    return {"name": name, "size": size, "usage": usage, "floor": floor}


def test_the_reserve_is_at_least_64_gib_on_a_large_disk():
    assert sizes.reserve(1000 * GIB, 10 * GIB) == 64 * GIB - 10 * GIB


def test_the_reserve_grows_with_the_system():
    # Twice the system, to stage an update beside it, and its steady growth.
    assert sizes.reserve(2000 * GIB, 40 * GIB) == 24 * GIB + 16 * GIB + 80 * GIB - 40 * GIB


def test_the_reserve_never_takes_more_than_half_of_a_small_disk():
    # As the installer sizes the first home on the development VM's 63 GiB disk.
    assert sizes.reserve(63 * GIB, 6 * GIB) == (63 * GIB - 12 * GIB) // 2


def test_one_home_gets_all_the_reserve_leaves():
    [(name, size)] = sizes.plan(free=50 * GIB, homes=[home("ada", 10 * GIB, 2 * GIB)], kept=20 * GIB)
    assert (name, size) == ("ada", 2 * GIB + 30 * GIB + 8 * GIB)


def test_signed_in_homes_share_equally():
    homes = [home("ada", 30 * GIB, 5 * GIB), home("bo", 2 * GIB, 1 * GIB)]
    # 10 free less 4 kept, and 25 + 1 unused inside the homes: 32, 16 each.
    assert dict(sizes.plan(free=10 * GIB, homes=homes, kept=4 * GIB)) == {"ada": 21 * GIB, "bo": 17 * GIB}


def test_shrinks_come_before_growth():
    homes = [home("bo", 2 * GIB, 1 * GIB), home("ada", 30 * GIB, 5 * GIB)]
    assert [name for name, _ in sizes.plan(free=10 * GIB, homes=homes, kept=4 * GIB)] == ["ada", "bo"]


def test_a_full_disk_leaves_each_home_its_headroom():
    # The system took the reserve and more: the home keeps room to write.
    assert sizes.plan(free=0, homes=[home("ada", 20 * GIB, 18 * GIB)], kept=10 * GIB) == [("ada", 19 * GIB)]


def test_a_home_never_shrinks_below_its_floor():
    assert sizes.plan(free=0, homes=[home("ada", 20 * GIB, 0, floor=3 * GIB)], kept=30 * GIB) == [("ada", 3 * GIB)]


def test_small_changes_are_left_alone():
    # Within 5% of its size: resizing would only churn the disk.
    assert sizes.plan(free=2 * GIB, homes=[home("ada", 40 * GIB, 2 * GIB)], kept=GIB) == []


def test_nobody_signed_in_changes_nothing():
    assert sizes.plan(free=100 * GIB, homes=[], kept=10 * GIB) == []


def test_a_home_signs_out_with_what_it_uses_and_its_headroom():
    assert sizes.leaving(home("ada", 40 * GIB, 5 * GIB)) == 6 * GIB


def test_a_home_already_small_signs_out_as_it_is():
    assert sizes.leaving(home("ada", 6 * GIB, 5 * GIB)) is None


def test_room_counts_what_signed_in_homes_can_give_up():
    homes = [home("ada", 40 * GIB, 10 * GIB)]
    # 5 free less 4 kept, and 30 unused less the headroom.
    assert sizes.room(free=5 * GIB, homes=homes, kept=4 * GIB) == 30 * GIB


def test_no_room_below_the_minimum():
    assert sizes.room(free=10 * GIB, homes=[], kept=3 * GIB) == 0
    assert sizes.room(free=11 * GIB, homes=[], kept=3 * GIB) == 8 * GIB


def test_plenty_left_is_ok():
    assert sizes.level(100 * GIB, capacity=500 * GIB) == "ok"


def test_low_is_below_16_gib_or_a_tenth():
    assert sizes.level(15 * GIB, capacity=100 * GIB) == "low"
    assert sizes.level(40 * GIB, capacity=500 * GIB) == "low"


def test_critical_is_below_8_gib():
    assert sizes.level(7 * GIB, capacity=100 * GIB) == "critical"


def test_full_leaves_less_than_the_headroom():
    assert sizes.level(GIB // 2, capacity=100 * GIB) == "full"
