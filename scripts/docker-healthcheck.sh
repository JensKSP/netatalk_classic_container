#!/bin/sh
# AppleTalk-only configurations have no TCP listener to probe. Check the
# master PID so neither an existing client session nor a zombie counts.
[ -r /var/lock/afpd ] || exit 1
read -r pid < /var/lock/afpd || exit 1
ps -o pid,stat,comm | awk -v pid="$pid" '
    $1 == pid && $2 !~ /^[ZX]/ && $3 == "afpd" { live = 1 }
    END { exit !live }
'
