# Netatalk Classic Container manual

[Overview](../README.md) · [Build](#build-the-image) · [Settings](#prepare-a-private-copy) ·
[Start](#import-and-start) · [Mac connection](#connect-from-a-mac) · [Help](#troubleshooting)

This walkthrough shares one folder named **CC** with a classic Macintosh.
Start with an empty folder and a dedicated account. Use a copy of a document
you can afford to lose for the first transfer.

## Before you start

- Use an isolated retrocomputing network. The template requests
  `NET_ADMIN` and `NET_BROADCAST` and uses
  [Docker host networking](https://docs.docker.com/engine/network/drivers/host/).
  The container shares the NAS network stack. Check all reachable interfaces,
  especially on a NAS with several network ports. Do not forward these services
  to the internet.
- Check whether another AFP service on the NAS is using TCP port 548.
  Docker port mappings have no effect in host mode.
- For AppleTalk over Ethernet, the Linux host needs
  [AppleTalk kernel support](https://netatalk.io/docs/Troubleshooting).
  The image alone cannot supply it. A Mac with an AFP over TCP/IP client can
  use an IP address even when AppleTalk discovery is unavailable.
- The example allows cleartext logins through `uams_clrtxt.so`. Remove that
  module from `AFPD_INSTANCE_default` if every client supports DHX or DHX2.
  Use a unique lab password. Anyone with access to the exported settings can
  read it. Replace any credentials reused from older versions of this example.

## Build the image

The [Dockerfile](../Dockerfile) builds
[Netatalk 2.4.10](https://github.com/Netatalk/netatalk/releases/tag/netatalk-2-4-10)
and [OpenSLP](https://github.com/openslp-org/openslp/commit/1bc8dadd446ffca391422da6e924f1395c7008bc)
on Alpine 3.25. It verifies the Netatalk archive by SHA-256, uses Meson
with system OpenSSL and pins the OpenSLP source commit. The legacy 2.x
line retains the AppleTalk, SLP and volume settings used by this project.

Build for the processor architecture of your NAS. From the repository root,
run each command after the previous one succeeds.

```sh
docker build -t netatalk_classic:latest .
sh tests/smoke.sh
docker save -o netatalk_classic.tar netatalk_classic:latest
```

The [smoke test](../tests/smoke.sh) starts the services with a temporary
account and a test folder inside a disposable container. It checks the
account ID, generated volume entry, CNID daemon, AFP reply on loopback and
the health signal before startup, during service and after AFP stops.
Docker disables external networking for this test. Check AppleTalk, Bonjour,
SLP and actual file transfers on your own isolated network.

If you built directly on the NAS, skip the image transfer. Otherwise, in
DSM's Docker package choose **Image → Add → From File** and select
`netatalk_classic.tar`. These menu names refer to the original DSM Docker
interface. Check the settings manually if your version cannot import this
export format.

## Prepare a private copy

Keep the tracked [NetatalkCC.json](../NetatalkCC.json) as a template.
From the repository root, create a private working copy on the machine where
you edit the settings.

```sh
umask 077
cp -n NetatalkCC.json NetatalkCC.local.json
```

If a copy already exists, `cp -n` leaves it in place. Git and Docker ignore
`*.local.json` in this checkout. Protect any other exports separately. Keep
the container stopped and automatic restart off until you finish setup.

### Configure the account

Under `env_variables`, each object has a `key` and a string `value`. Add the
first two entries in your **local copy** and review the remaining ones.

| Key | Value to use |
| --- | --- |
| `ACCOUNT_bridge` | `bridge` creates the container user named in the share rules. |
| `PASSWORD_bridge` | A new password for that account. The startup script interprets backslash escapes, so avoid backslashes and line breaks. |
| `UID_bridge` | The numeric UID that has access to the NAS test folder. Replace the example `1027`. |
| `PRIMARY_GROUP_bridge` | An existing container group, such as `users`. |
| `GROUPS_bridge` | Additional container groups, comma-separated. Leave empty if none. |
| `TIMEZONE` | A zone name such as `Europe/Brussels`. |

For a different username, change the account value, the corresponding key
suffixes and the share's `allow` and `rwlist` names together. A custom
`GROUP_name` entry creates a group with the numeric GID you supply.
The optional `AFPPASSWD_bridge` takes a complete private `afppasswd` record
for random-number authentication. The example's
[authentication modules](../etc/netatalk/afpd.conf) do not require it.

### Configure the network

The value of `ATALKD_INTERFACE_eth1` becomes a line in
[atalkd.conf](../etc/netatalk/atalkd.conf). Editing the key suffix alone
does not change the interface. The example value after JSON decoding is

```text
eth1 -router -phase 2 -net 100-1000 -addr 100.128 -zone "bostonsp"
```

- Replace `eth1` with the NAS interface facing the classic Mac.
- `-router` enables single-interface AppleTalk routing. The range `100-1000`
  and address `100.128` are AppleTalk network and node numbers, separate from
  IP addressing. Use them only when they match your isolated network.
- If another AppleTalk router serves the segment, agree on the network
  settings first. For a non-routing interface, a line such as
  `eth1 -dontroute` leaves discovery to the network. Avoid advertising a
  conflicting range or zone.
- Set `ATALKZONE` to the active zone with an `@` prefix, such as `@bostonsp`.
  Omit the variable on a network without zones. Keep quotes escaped as
  `\"` within JSON strings.

`AFPD_INSTANCE_default` supplies the AFP service definition.
`-transall` requests both AppleTalk and TCP/IP. The Mac code page, log
level, authentication modules and SLP registration are part of this line.

### Configure the volume

In `volume_bindings`, change `host_volume_file` from `/CC` to the DSM folder
you prepared. Keep `mount_point` at `/shares/CC` and the binding writable
for the test. The three names serve different purposes.

| Example | Meaning |
| --- | --- |
| `/CC` | Folder on the NAS as represented in the DSM export. |
| `/shares/CC` | Container path. Must match the first field of `SHARE_CC`. |
| `"CC"` | Volume name displayed on the Mac. |

`SHARE_CC` allows `bridge` to mount and write to the volume. The NAS must
also grant that UID access. `volsizelimit:500` changes the size reported to
clients in MiB. Enforce any actual quota on the NAS. Back up the folder
including its AppleDouble metadata.

For another volume, add a binding and a matching `SHARE_` entry with its
own name and path. `VOLUME_DEFAULT_OPTIONS` sets the defaults for all shares.
See [AppleVolumes.default](../etc/netatalk/AppleVolumes.default) for the
available options.

### Optional Bonjour discovery

For a classic Mac using the Chooser, remove the two bindings for
`/var/run/avahi-daemon/socket` and `/var/run/dbus` from your local copy.
Keep the data binding. These host sockets are separate from AppleTalk.

Some Mac OS X clients use Bonjour (mDNS). If you need that discovery path,
review the host access it grants before retaining the two bindings. The
example expects DSM-visible paths under `/docker/run` pointing to the NAS
Avahi socket and system D-Bus directory. Verify both sources exist on your
NAS and resolve to the intended services. Try a direct AFP connection first.

## Import and start

1. Confirm `image` matches the loaded tag, normally `netatalk_classic:latest`.
   If Python 3 is available, check JSON syntax locally without printing secrets.

   ```sh
   python3 -m json.tool NetatalkCC.local.json >/dev/null
   ```

2. In DSM's Docker package, choose **Container → Settings → Import** and
   select **NetatalkCC.local.json**. Review the network, account and mounts
   before choosing **Start**.
3. Check the log and running processes on the NAS, using the DSM interface
   or these commands if your account has Docker access.

   ```sh
   docker logs --tail 80 NetatalkCC
   docker top NetatalkCC
   docker exec NetatalkCC id bridge
   ```

Look for `afpd` for file sharing, `atalkd` for AppleTalk, and the expected
numeric UID. The [health check](../scripts/docker-healthcheck.sh) checks
the master `afpd` process even for AppleTalk-only setups. A healthy process
does not guarantee discovery, authentication or write access. Verify the
share from a client.

## Connect from a Mac

1. Enable AppleTalk on Ethernet. Open **Chooser**, select **AppleShare**
   and choose the configured zone if the Mac lists zones.
2. Select the server. Its advertised name defaults to the hostname seen by
   Netatalk. On clients offering **Server IP Address**, you can instead
   enter the NAS IP address.
3. Sign in as a registered user with your dedicated account and select **CC**.
4. Save a small document on the volume. Confirm the file appears in the
   intended NAS folder. Eject the volume, reconnect and open the document.
   Check its contents and Mac file type.

## Change the configuration

The [entrypoint](../scripts/entrypoint.sh) writes accounts and configuration
only on the first start, then creates `/.initialized`. A restart reuses the
existing files. To apply changed environment settings, eject mounted volumes,
back up the share, stop the old container and create a fresh container from
the updated private copy. Reuse the data folder and verify the share again.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| An old build reports missing large file support | Check that your [Dockerfile](../Dockerfile) uses Meson and the 2.4.10 release archive. The older fork's configure probe failed on newer compilers. |
| `cnid_metad` exits with `setlimits` | Check the container's hard file descriptor limit. Netatalk needs at least 65,535 for the catalog service. |
| Server missing in Chooser | Check Ethernet, host AppleTalk support, the interface in the value, zone and any existing router. Try the NAS IP on a TCP-capable client. |
| IP works, Bonjour discovery fails | Check the [optional host sockets](#optional-bonjour-discovery) and the host Avahi service. |
| Connection refused | Check the logs for an AFP startup error and another service occupying TCP 548. |
| Login fails | Compare the username, password key suffix, enabled authentication modules and client support. Check that the account exists inside the container. |
| Login works, volume missing or read-only | Match the mount path and letter case, share rules, mount mode, UID and NAS permissions. |
| Changes appear to have no effect | Check whether the log says `already initialized`. [Recreate the container](#change-the-configuration) with the edited settings. |

[Back to the project](../README.md)
