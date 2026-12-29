#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
[[ $# == 1 && $EUID == 0 ]]
src=$(realpath "$1")
(cd "$src" && sha256sum --strict -c SHA256SUMS)
record=$(getent group 65532 || true)
[[ -z "$record" || ${record%%:*} == r3-fan-web ]] || { echo 'Group 65532 already assigned.' >&2; exit 1; }
if ! getent passwd r3-fan-web >/dev/null; then
    systemd-sysusers - <<'SYSUSERS'
g r3-fan-web 65532
u r3-fan-web -:r3-fan-web "R3 Fan Control" /nonexistent /usr/sbin/nologin
SYSUSERS
fi
[[ $(id -u r3-fan-web) != 0 && $(id -g r3-fan-web) == 65532 ]]
[[ $(getent passwd r3-fan-web | cut -d: -f7) == /usr/sbin/nologin ]]
install -d -m 0755 /opt/r3-fan/web /usr/share/doc/r3-fan
install -m 0644 "$src"/{agent.py,setup-key.py} /opt/r3-fan/
install -m 0644 "$src"/{index.html,web.py} /opt/r3-fan/web/
install -m 0644 "$src"/{r3-control@fan.service,r3-fan-web.service} /etc/systemd/system/
install -m 0644 "$src"/{LICENSE,source.txt,SHA256SUMS} /usr/share/doc/r3-fan/
# Keep hardware control opt-in until PWM polarity and airflow pass on the board.
