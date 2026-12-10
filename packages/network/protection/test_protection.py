"""packages/network/protection: the firewall lets in nothing the computer did
not ask for, but a test machine's SSH; the computer answers no one for its
name; and the time comes only from servers that prove who they are."""

import configparser
import re

import pytest
from testkit import package_dir

pytestmark = pytest.mark.unit

HERE = package_dir(__file__) / "protection"


def text(name):
    return (HERE / name).read_text()


def rules():
    return [line.strip() for line in text("firewall.nft").splitlines()
            if line.strip() and not line.strip().startswith("#")]


def unit(path):
    parser = configparser.ConfigParser(strict=False, interpolation=None)
    parser.optionxform = str
    parser.read_string(path.read_text())
    return parser


def test_the_firewall_drops_what_it_does_not_accept():
    assert "type filter hook input priority filter; policy drop;" in rules()


def test_the_firewall_opens_no_port_but_the_ones_added_later():
    # A port is opened only into @open, as shapebit-firewall-ssh.service does.
    ports = [rule for rule in rules() if "dport" in rule]
    assert ports == ["udp dport dhcpv6-client ip6 saddr fe80::/10 accept", "tcp dport @open accept"]


def test_the_firewall_replaces_itself_when_loaded_again():
    # Reloading would otherwise add every rule a second time.
    assert rules()[:2] == ["table inet firewall", "delete table inet firewall"]


def test_the_firewall_is_in_place_before_any_network():
    service = unit(HERE / "firewall.service")
    assert "network-pre.target" in service["Unit"]["Before"].split()
    assert service["Unit"]["DefaultDependencies"] == "no"


def test_ssh_is_opened_only_with_the_test_machines_credential():
    service = unit(HERE / "firewall-ssh.service")
    assert service["Unit"]["ConditionCredential"] == "ssh.listen"
    assert service["Service"]["ExecStart"] == "/usr/sbin/nft add element inet firewall open { 22 }"


def test_both_units_are_enabled_by_the_preset():
    assert text("firewall.preset").split("\n")[:2] == ["enable shapebit-firewall.service", "enable shapebit-firewall-ssh.service"]


def test_the_computer_answers_no_one_for_its_name():
    resolve = unit(HERE / "resolved.conf")["Resolve"]
    assert (resolve["LLMNR"], resolve["MulticastDNS"]) == ("no", "no")


def test_every_time_server_is_authenticated():
    lines = [line.split() for line in text("chrony.conf").splitlines() if line and not line.startswith("#")]
    servers = [line for line in lines if line[0] in ("server", "pool", "peer", "sourcedir", "refclock")]
    assert len(servers) >= 2 and all(line[0] == "server" and "nts" in line for line in servers)


def test_the_clock_moves_only_when_two_servers_agree():
    assert re.search(r"^minsources 2$", text("chrony.conf"), re.M)


def test_chronyd_reads_these_settings():
    exec_start = text("chronyd.conf").splitlines()
    assert "ExecStart=/usr/sbin/chronyd -n -f /usr/share/shapebit/network/chrony.conf $OPTIONS" in exec_start
