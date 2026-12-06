#!/usr/bin/env bash
# Run on a disposable GitHub-hosted Ubuntu runner, not on a developer's host.
set -euo pipefail

sudo apt-get update
sudo apt-get install -y bubblewrap apparmor-profiles apparmor-utils
bwrap --version

probe() {
    # Include the fresh proc mount and private network namespace used by Lake.
    bwrap --ro-bind / / --tmpfs /tmp --dev /dev --proc /proc \
        --clearenv --unshare-all --die-with-parent --new-session \
        --chdir / -- /bin/true
}

if ! probe; then
    echo 'Default Bubblewrap sandbox failed; trying the distribution AppArmor profile.'
    profile=/etc/apparmor.d/bwrap-userns-restrict
    if [[ ! -f "$profile" ]]; then
        source_profile=/usr/share/apparmor/extra-profiles/bwrap-userns-restrict
        if [[ ! -f "$source_profile" ]]; then
            echo 'Distribution Bubblewrap profile unavailable; sandbox verification cannot proceed.' >&2
            exit 1
        fi
        sudo install -m 0644 "$source_profile" "$profile"
    fi
    sudo apparmor_parser -r "$profile"
    probe
fi

echo 'Bubblewrap sandbox preflight passed (including proc and isolated network).'
