# Netatalk Classic Container

**Mount a Synology folder on a classic Macintosh.** On a Mac running System 7,
open **Chooser → AppleShare** to find the volume over AppleTalk. This project
packages Netatalk 2.x and OpenSLP in a Docker image. Macs with an AFP over
TCP/IP client can also connect directly to the NAS.

[Setup manual](docs/manual.md) · [DSM template](NetatalkCC.json) ·
[Connection test](docs/manual.md#connect-from-a-mac) · [Troubleshooting](docs/manual.md#troubleshooting)

```text
Classic Mac             NetatalkCC                     Synology NAS
CC:Letter    ──AFP──▶   /shares/CC/Letter  ──mount──▶  CC/Letter
```

> [!IMPORTANT]
> **Legacy build.** The current Alpine build stops at Netatalk's large file
> support check. See the [build notes](docs/manual.md#build-the-image) before
> preparing a NAS. The setup below assumes a successful build or an existing
> compatible image.

## From the NAS to the Finder

1. **Plan an isolated network.** The supplied configuration uses the host
   network, advertises an AppleTalk zone as a router and allows cleartext
   authentication. Keep these services off the internet and untrusted LANs.
2. **Prepare a private configuration.** Map a dedicated test folder, set the
   interface and zone, and [add your own account](docs/manual.md#configure-the-account).
   The example contains no login credentials.
3. **Import and verify.** Load the image and your edited configuration in DSM.
   Mount **CC**, copy a file, eject the volume and reopen the file after
   reconnecting. Docker's health indicator alone cannot verify AFP.

## Inside the container

| File | Role |
| --- | --- |
| [Dockerfile](Dockerfile) | Builds OpenSLP and Netatalk from source on Alpine Linux. |
| [NetatalkCC.json](NetatalkCC.json) | Example Synology export with network, volume and environment settings. |
| [entrypoint.sh](scripts/entrypoint.sh) | Creates local accounts and writes the [Netatalk configuration](etc/netatalk/) on first start. |
| [netatalk.sh](scripts/netatalk.sh) | Starts logging, OpenSLP and [Netatalk services](scripts/netatalk.init.sh), then follows the log. |

To share another folder, see the [volume settings](docs/manual.md#configure-the-volume)
and the [procedure for applying changes](docs/manual.md#change-the-configuration).
