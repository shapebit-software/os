"""The installed system: networking, within QEMU's user network: the checks need
no connection beyond the host; and what protects it on a network
(packages/network/protection)."""

import json

import pytest

pytestmark = pytest.mark.system_installed


GATEWAY = "10.0.2.2"


def test_networkmanager_connected_the_wired_network(sh):
    assert sh("nmcli -g STATE general").strip() == "connected"
    devices = [line.split(":") for line in sh("nmcli -t -f TYPE,STATE device").splitlines()]
    assert ["ethernet", "connected"] in devices


def test_interface_has_an_address_by_dhcp(sh):
    links = json.loads(sh("ip -json -4 address show scope global"))
    assert [address for link in links for address in link["addr_info"]]


def test_default_route_is_the_gateway(sh):
    routes = json.loads(sh("ip -json route show default"))
    assert routes and routes[0]["gateway"] == GATEWAY


def test_a_name_server_is_configured(sh):
    assert "nameserver" in sh("cat /etc/resolv.conf")


def test_gateway_answers_over_tcp(host):
    # From the machine, with its bash's /dev/tcp. Whether the host listens on
    # this port does not matter: a refusal is an answer; timeout's 124 is none.
    result = host.run(f"timeout 10 bash -c 'exec 3<>/dev/tcp/{GATEWAY}/22'")
    assert result.rc == 0 or "Connection refused" in result.stderr, result.stderr


def test_ssh_answers_in_a_test_machine(sh):
    # Started by the credential ssh.listen, which testkit's machines pass
    # (systemd-ssh-generator), not by sshd.service, which is off.
    assert sh("timeout 10 bash -c 'exec 3<>/dev/tcp/127.0.0.1/22; head -c 8 <&3'") == "SSH-2.0-"


def test_the_firewall_drops_what_it_does_not_accept(sh):
    chain = json.loads(sh("nft -j list chain inet firewall input"))["nftables"]
    [details] = [item["chain"] for item in chain if "chain" in item]
    assert (details["hook"], details["policy"]) == ("input", "drop")


def test_the_firewall_opens_only_ssh_in_a_test_machine(sh):
    open_set = json.loads(sh("nft -j list set inet firewall open"))["nftables"]
    [details] = [item["set"] for item in open_set if "set" in item]
    assert details["elem"] == [22]


def listeners(sh):
    """What listens on an address other than the computer's own: protocol,
    address and port."""
    found = set()
    for line in sh("ss -Hlntu").splitlines():
        protocol, *_, local, _peer = line.split()
        address, port = local.rsplit(":", 1)
        address = address.strip("[]").split("%")[0]
        if not (address.startswith("127.") or address == "::1"):
            found.add((protocol, address, int(port)))
    return found


def test_nothing_listens_on_the_network_but_ssh_and_dhcpv6(sh):
    # DHCPv6's client, on the link-local address, which the firewall lets
    # its replies reach.
    assert {(protocol, port) for protocol, _, port in listeners(sh)} <= {("tcp", 22), ("udp", 546)}


def test_the_computer_answers_no_one_for_its_name(sh):
    status = sh("resolvectl status")
    assert "-LLMNR" in status and "-mDNS" in status


def test_the_time_comes_only_from_authenticated_servers(sh):
    # chronyd reads ShapeBit's settings (packages/network/protection), each
    # server with NTS; none from DHCP.
    assert "/usr/share/shapebit/network/chrony.conf" in sh("systemctl show -p ExecStart chronyd")
