#!/bin/sh
# shellcheck shell=busybox

# Netatalk 2.x closes each descriptor up to the soft limit on startup.
# Some container hosts set it above a billion. Leave the hard limit intact.
limit=$(ulimit -Sn)
if [ "$limit" = unlimited ] || [ "$limit" -gt 65536 ]; then
    ulimit -Sn 65536
fi

/container/scripts/syslogd.init.sh start
/container/scripts/slpd.init.sh start
/container/scripts/netatalk.init.sh start

tail -f /var/log/messages

