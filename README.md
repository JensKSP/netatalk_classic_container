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

> [!WARNING]
> Use a dedicated, isolated network. The DSM example uses host networking,
> acts as an AppleTalk router and allows cleartext logins. Keep these
> services off the internet and untrusted LANs.

## Build and test

With Docker installed, run these commands from the repository root on a
machine with the same CPU architecture as the NAS.

```sh
docker build -t netatalk_classic:latest .
sh tests/smoke.sh
```

The [smoke test](tests/smoke.sh) uses a disposable container with only
loopback networking. It checks AFP startup and shutdown without mounting any
NAS data. [Build and transfer the image](docs/manual.md#build-the-image)

## From the NAS to the Finder

1. **Check the host.** AppleTalk requires kernel support on the NAS.
   For AFP over TCP/IP, make sure port 548 is free.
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
