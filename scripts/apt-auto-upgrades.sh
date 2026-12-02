#!/usr/bin/env bash
set -euo pipefail

[ "$EUID" -eq 0 ] || { echo "Run this script as root." >&2; exit 1; }

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y unattended-upgrades

cat > /etc/apt/apt.conf.d/52unattended-upgrades-local <<'EOF'
Unattended-Upgrade::Automatic-Reboot "false";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
EOF

cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF

# Debian derivatives such as LMDE name their release differently from the Debian release they
# are built on (faye vs bookworm), so the stock patterns (${distro_codename}-security) never match
# Debian's security archive there and nothing would be upgraded. Allow Debian's security archive by
# origin and label, without a codename: apt only sees the release that sources.list enables, so
# the rule keeps working when the system moves to the next Debian base (bookworm -> trixie).
os_release() { sed -n "s/^$1=//p" /etc/os-release | tr -d '"'; }
debian_codename=$(os_release DEBIAN_CODENAME)
own_codename=$(os_release VERSION_CODENAME)
derivative_conf=/etc/apt/apt.conf.d/52unattended-upgrades-debian-base
if [ -n "$debian_codename" ] && [ "$debian_codename" != "$own_codename" ]; then
    cat > "$derivative_conf" <<'EOF'
Unattended-Upgrade::Origins-Pattern {
        "origin=Debian,label=Debian-Security";
};
EOF
else
    rm -f "$derivative_conf"
fi

systemctl enable --now apt-daily.timer apt-daily-upgrade.timer

printf '\n\033[1;32m%s\n%s\n%s\033[0m\n' \
    '============================================================' \
    ' Automatic APT security updates configured successfully.' \
    '============================================================'
