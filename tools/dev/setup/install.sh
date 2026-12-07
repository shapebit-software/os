#!/usr/bin/env bash
# Install ShapeBit's development setup (tools/README.md#getting-started), with
# Bash alone, so it runs before Python is there:
#   curl -fsSL https://shapebit.software/dev | bash
#   bash tools/dev/setup/install.sh   # in a checkout; make setup runs it too
# It installs what the host lacks (Debian/Ubuntu, Fedora, Arch, or ShapeBit),
# asking first; clones the repository unless it runs in a checkout; installs the
# sbd launcher, with the checkout it uses outside one; lets this user use KVM
# and the engine, Docker or rootful Podman; then runs dev setup.
# Usage: install.sh [--yes] [FOLDER]   (FOLDER: where to clone, ~/ShapeBit/os)
set -euo pipefail

REPOSITORY=https://github.com/shapebit-software/os.git
OS_RELEASE=${OS_RELEASE:-/etc/os-release}
KVM=${KVM:-/dev/kvm}
DOCKER_SOCKET=${DOCKER_SOCKET:-/var/run/docker.sock}
PODMAN_SOCKET=${PODMAN_SOCKET:-/run/podman/podman.sock}
yes=

ask() {
    local answer=
    if [[ -n $yes ]]; then echo "$1 yes"; return 0; fi
    printf '%s [y/N] ' "$1"
    { read -r answer </dev/tty; } 2>/dev/null || echo
    [[ $answer == [yY]* ]]
}

run() { echo "+ $*"; "$@"; }

# The family of this Linux, by /etc/os-release: shapebit, debian, fedora, arch, or none.
family() {
    local ID= ID_LIKE=
    # shellcheck disable=SC1090
    [[ -r $OS_RELEASE ]] && source "$OS_RELEASE"
    for id in $ID $ID_LIKE; do
        case $id in shapebit | debian | fedora | arch) echo "$id"; return ;; ubuntu) echo debian; return ;; esac
    done
    echo none
}

# The packages that provide what the host lacks: Python, Git, Make, and an engine.
lacking() {
    local -A python=([debian]=python3 [fedora]=python3 [arch]=python)
    local -A engine=([debian]=docker.io [fedora]=podman [arch]=docker)
    command -v python3 >/dev/null || echo "${python[$1]:-python3}"
    command -v git >/dev/null || echo git
    command -v make >/dev/null || echo make
    command -v docker >/dev/null || command -v podman >/dev/null || echo "${engine[$1]:-docker-or-podman}"
}

install_packages() {
    local -a packages
    mapfile -t packages < <(lacking "$1")
    ((${#packages[@]})) || return 0
    local -A command=([debian]="sudo apt-get install -y" [fedora]="sudo dnf install -y"
        [arch]="sudo pacman -S --needed --noconfirm")
    if [[ -z ${command[$1]:-} ]]; then
        echo "missing: ${packages[*]}: install them (README.md#requirements), then run this again" >&2
        return 1
    fi
    ask "Install ${packages[*]} (${command[$1]} ${packages[*]})?" || {
        echo "missing: ${packages[*]}" >&2
        return 1
    }
    # shellcheck disable=SC2086
    run ${command[$1]} "${packages[@]}"
}

# The checkout that this script is in, or the folder it runs in; else none.
checkout() {
    local folder here=
    # Piped into bash, the script has no file, so no folder of its own.
    [[ -f ${BASH_SOURCE[0]:-} ]] && here=$(dirname -- "${BASH_SOURCE[0]}")/../../..
    for folder in ${here:+"$here"} "$PWD"; do
        folder=$(git -C "$folder" rev-parse --show-toplevel 2>/dev/null) || continue
        [[ -f $folder/tools/dev/dev.py ]] && { echo "$folder"; return; }
    done
    return 0
}

# Whether this user may use KVM and the engine; joins their groups, asking
# first, which takes effect at the next sign-in. Fails while it does not.
access() {
    local ready=0
    if [[ ! -e $KVM ]]; then
        echo "missing: $KVM: turn on virtualization in the firmware's settings" >&2
        return 1
    fi
    if [[ ! -w $KVM ]]; then
        ask "Join the group kvm, to run VMs (sudo usermod -aG kvm $USER)?" && run sudo usermod -aG kvm "$USER"
        ready=1
    fi
    if command -v docker >/dev/null && ! command -v podman >/dev/null; then
        if [[ ! -e $DOCKER_SOCKET ]] && command -v systemctl >/dev/null &&
            ask "Start Docker now and at boot (sudo systemctl enable --now docker.service)?"; then
            run sudo systemctl enable --now docker.service
        fi
        if [[ ! -w $DOCKER_SOCKET ]]; then
            ask "Join the group docker, to use Docker (sudo usermod -aG docker $USER)?" &&
                run sudo usermod -aG docker "$USER"
            ready=1
        fi
    fi
    # Rootful Podman, unless Docker is usable, as dev setup chooses: the
    # development image reaches its socket, which a drop-in gives this user's group.
    if command -v podman >/dev/null && ! { command -v docker >/dev/null && [[ -w $DOCKER_SOCKET ]]; } &&
        [[ ! -w $PODMAN_SOCKET ]]; then
        local group dropin=/etc/systemd/system/podman.socket.d/group.conf
        group=$(id -gn)
        if ask "Let the group $group use rootful Podman's socket, as root can ($dropin; sudo)?"; then
            run sudo mkdir -p "$(dirname "$dropin")"
            run sudo tee "$dropin" >/dev/null <<<$'[Socket]\nSocketGroup='"$group"$'\nSocketMode=0660'
            run sudo systemctl daemon-reload
            run sudo systemctl enable podman.socket
            run sudo systemctl restart podman.socket
        else
            ready=1
        fi
    fi
    return $ready
}

main() {
    local folder=
    for argument; do
        case $argument in --yes) yes=1 ;; -*) echo "usage: install.sh [--yes] [FOLDER]" >&2; exit 2 ;; *) folder=$argument ;; esac
    done
    local os
    os=$(family)
    [[ $os == shapebit ]] || install_packages "$os"

    local root
    root=$(checkout)
    if [[ -z $root ]]; then
        root=$(realpath -m -- "${folder:-$HOME/ShapeBit/os}")
        run git clone "$REPOSITORY" "$root"
    fi

    # The launcher, and the checkout it uses outside one, unless one is set that is still there.
    install -Dm755 "$root/tools/dev/setup/sbd" "$HOME/.local/bin/sbd"
    echo "installed $HOME/.local/bin/sbd"
    local config=${XDG_CONFIG_HOME:-$HOME/.config}/sbd/checkout
    if [[ ! -d $(cat "$config" 2>/dev/null) ]]; then
        mkdir -p "$(dirname "$config")" && echo "$root" >"$config"
        echo "sbd uses $root outside a checkout ($config)"
    fi
    [[ :$PATH: == *":$HOME/.local/bin:"* ]] ||
        echo "note: $HOME/.local/bin is not on PATH; add it in the shell's profile to type sbd anywhere"

    if ! access; then
        echo "not ready: see above; after a new group, sign in again; then run sbd setup in $root" >&2
        exit 1
    fi
    cd "$root"
    exec python3 tools/dev/dev.py setup ${yes:+--yes}
}

main "$@"
