#!/bin/sh
# Exercise the real startup path in a disposable container with only loopback.
set -eu
image=${1:-netatalk_classic:latest}

docker run --rm --network none -i --entrypoint /bin/sh "$image" -s <<'TEST'
set -eu
health=/container/scripts/docker-healthcheck.sh
if "$health"; then
    echo "Missing afpd reported healthy" >&2
    exit 1
fi

export ACCOUNT_bridge=bridge UID_bridge=1027 PRIMARY_GROUP_bridge=users
PASSWORD_bridge=$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' ')
export PASSWORD_bridge
export AFPD_INSTANCE_default='- -tcp -noddp -uamlist uams_dhx.so,uams_dhx2.so -nouservol'
export VOLUME_DEFAULT_OPTIONS=':DEFAULT: options:upriv,usedots'
export SHARE_CC='/shares/CC "CC" allow:bridge rwlist:bridge'
mkdir -p /shares/CC
chown 1027:100 /shares/CC

# A networkless container cannot advertise a zone or reach multicast peers.
/container/scripts/entrypoint.sh /container/scripts/netatalk.sh >/tmp/startup.log 2>&1 &
for _ in $(seq 1 20); do
    if timeout 3 asip-status 127.0.0.1 >/tmp/status 2>&1; then
        break
    fi
    sleep 1
done
if ! grep -q 'Reply: DSIGetStatus' /tmp/status; then
    cat /tmp/startup.log /tmp/status >&2
    exit 1
fi
grep 'Machine type: Netatalk' /tmp/status
grep 'UAMs: .*DHX2' /tmp/status
test "$(id -u bridge)" = 1027
grep -Fx "$SHARE_CC" /opt/netatalk/etc/netatalk/AppleVolumes.default
pgrep -x cnid_metad >/dev/null
"$health"

kill "$(cat /var/lock/afpd)"
sleep 1
if "$health"; then
    echo "Stopped afpd reported healthy" >&2
    exit 1
fi
echo "AFP startup, loopback status and health checks passed"
TEST
