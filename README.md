**English** | [Русский](README.ru.md)

# W522A / W155S1 Wi‑Fi driver for X96 Max Plus 100W on Linux 6.18.66

Open-source port of the Amlogic **aml-w1** SDIO driver for the **Amlogic W155S1 / W522A**
combo chip (Fn‑Link K255B‑SR, 1T1R 802.11ac + Bluetooth) to the Armbian mainline kernel
from ophub.

Tested configuration: **X96 Max Plus 100W (S905X3 / SM1), Armbian 26.11.0 noble,
kernel 6.18.66-ophub, aarch64, GCC 15.3.1**.

> This is an independent build on top of
> [Aexe-Software/W522A-Driver-Linux](https://github.com/Aexe-Software/W522A-Driver-Linux) v2.4.
> It adds the 6.18.66 kernel port and offline installation. The v2.4 Wi‑Fi/BT fixes from
> the upstream repository are preserved; the original detailed description is in
> [docs/README-legacy-en.md](docs/README-legacy-en.md).

## Supported board

| | |
|---|---|
| Board | X96 Max Plus 100W; Amlogic S905X3 / SM1, 4 GB RAM, 32 GB eMMC |
| Wi‑Fi | Amlogic W155S1 / W522A (Fn‑Link K255B‑SR), SDIO |
| OS | Armbian 26.11.0 noble (ophub), aarch64 |
| Kernel | 6.18.66-ophub; matching headers at `/lib/modules/$(uname -r)/build` are required |
| Toolchain | Arm GNU Toolchain 15.3 (aarch64), GCC 15.3.1 |

**Not for X96 Max Plus Ultra (S905X4 / SC2, W150S1).** Ultra has a different SoC and a
different kernel/driver support package. Do not use this DTB/module on Ultra, or vice versa.

> **A note on the model name.** The upstream README calls the box "W100"; there is no
> factory W100 marking on the board — it is a transposition of "100W". The tested unit is
> **X96 Max Plus 100W**: QC sticker `F0311 9001 QCPASS 4+32+W522A`, board
> `Q5X3_141 V4.1 20112`, S905X3 SoC, 4 GB RAM, 32 GB Samsung eMMC, Fn‑Link K255B‑SR
> module (Amlogic W522A / W155S1), 10/100 Mbit/s Ethernet only. Armbian from ophub boots
> it with the **`X96-Max+_A100`** profile and DTB `meson-sm1-x96-max-plus-a100.dtb`, so
> the device-tree `model` is `X96 MAX+ A100`. This does not change the Wi‑Fi hardware: the
> ophub database lists AM7256 for the typical A100, while this unit has W522A. The 2101W
> has a JL2101 and 1 Gbit/s Ethernet — this unit is not that one.

## What was tested

- `sudo ./install.sh build` exits with code **0**;
- `vlsicomm.ko` and `aml_sdio.ko` are built and installed;
- `modinfo`: `vermagic: 6.18.66-ophub SMP preempt mod_unload aarch64`;
- after loading, interface `w522a` (type managed) is created; `lsmod` shows `vlsicomm`
  and `aml_sdio`;
- `iw dev w522a scan dump` returned a list of Wi‑Fi networks on this board;
- `dmesg` after loading shows no `Oops`, `BUG`, or `Call trace`.

**Testing scope:** on 6.18.66 we verified the build, module load, interface creation and
scanning. AP/STA under load and Bluetooth were not separately re-tested on 6.18.66.
Details are in [docs/PORT-6.18.66.md](docs/PORT-6.18.66.md).

## Changes for 6.18.66

- updated `cfg80211_ops` signatures: `wireless_dev` in key/station callbacks,
  `enum nl80211_key_type`, `net_device` for `start_ap`/`stop_ap`/`change_beacon`,
  `mgmt_tx` with `cookie` by value, `remain_on_channel` with `rx_addr`;
- `cfg80211_new_sta()` / `cfg80211_del_sta()` now take `wireless_dev`;
- timer APIs: `timer_delete()` / `timer_delete_sync()`, `hrtimer_setup()`;
- local `michael_mic()` renamed to `w522a_michael_mic()` to avoid a collision with the
  kernel function declared in `<linux/ieee80211.h>`;
- fixed incomplete manual edits from earlier porting attempts (`dev`/`ndev`/`wdev`,
  `*cookie`);
- `install.sh` no longer relies on the `gcc-15` apt package, which is absent in Ubuntu
  Noble: if `gcc-15` is missing it installs ophub's official aarch64 toolchain into
  `/usr/local/toolchain` (SHA‑256 verified) and creates `/usr/local/bin/gcc-15`;
- offline mode: if `toolchain/arm-gnu-toolchain-15.3.rel2-aarch64-aarch64-none-linux-gnu.tar.xz`
  is present, the script uses it **without network access**.

## Installation

### Option 1: from source (network is only needed if the toolchain is absent)

```bash
git clone https://github.com/ZlojMuzhik/W522A-Driver-Linux-6.18.git W522A-Driver-Linux
cd W522A-Driver-Linux
sudo ./install.sh build
```

If `gcc-15` is missing, `install.sh` downloads the official
[Arm GNU Toolchain 15.3 from ophub](https://github.com/ophub/kernel/releases/download/toolchain/arm-gnu-toolchain-15.3.rel2-aarch64-aarch64-none-linux-gnu.tar.xz)
and verifies its SHA‑256. Requires `make`, `tar`, `xz`, `sha256sum`, and `curl` or
`wget`; all are already present on the tested Armbian image.

### Option 2: offline archive from Releases

The release contains **`W522A-Driver-Linux-k6.18.66-offline.tar.gz`** — sources plus the
toolchain. [Download the archive](https://github.com/ZlojMuzhik/W522A-Driver-Linux-6.18/releases/latest/download/W522A-Driver-Linux-k6.18.66-offline.tar.gz).
No network access is needed:

```bash
tar -xzf W522A-Driver-Linux-k6.18.66-offline.tar.gz -C /root/
cd /root/W522A-Driver-Linux
sudo ./install.sh build
```

SHA‑256 of the offline archive:
`00cbc68dc16ea49ef334c1cd817b4d8b9139cb322fe607602dc59f6768aaa75a`
(also in [SHA256SUMS](SHA256SUMS) and the release description).

### After installation

The driver is configured for autoload (`/etc/modules-load.d/w522a.conf`); its modules are
installed under `/lib/modules/6.18.66-ophub/kernel/drivers/net/wireless/aml-w1/`.
The driver must be rebuilt when the kernel is updated.

> **Never run `rmmod vlsicomm` on a running system.** Its cleanup path does not safely
> join its kernel threads — a kernel Oops is possible. Reboot the box to reload the module.

## RF tables and configuration

The driver requests its RF table through `request_firmware()` from `/lib/firmware/aml/`.
The tested Armbian image from ophub already includes `/lib/firmware/aml/` with W1 tables
(including `aml_wifi_rf_0333.txt`, `aml_wifi_rf_fn_link.txt`, `aml_wifi_rf.txt`).
If they are missing, use the generic tables in `driver/firmware/` or the files in
`driver/vmac/aml_wifi_rf_*.txt`.

`install.sh` currently does **not copy** configuration files: the top-level `config/`,
`firmware/`, and `scripts/` directories do not exist in this tree. The driver runs in
CONFIG‑LESS mode on built-in values. For manual configuration, copy
`aml_wifi_drv_cfg_*.conf` from `driver/vmac/` to `/etc/aml-wifi/` and reboot the box.

## Security and transparency

I cannot give a formal "100% virus-free" guarantee — nobody can. But there is no opaque
installer or prebuilt `.ko` from an unknown author here:

- the driver is built on the box from open sources (GPL‑2.0, see [LICENSE](LICENSE));
- git contains **no prebuilt `.ko`** for 6.18.66 — `vlsicomm.ko` and `aml_sdio.ko` are
  built locally from source;
- the upstream tree retains original binary components from upstream: the Bluetooth
  firmware `driver/bt/firmware/aml_w155s2_bt_uart.bin`, prebuilt bluealsa executables
  (`bluealsa`, `bluealsa-aplay`, `bluealsa-cli`), two bluealsa ALSA plugins and a man page
  in `driver/bt/prebuilt/`, and the board DTB
  `driver/meson-sm1-x96-max-plus-w100-v2.1.dtb`. These are not our builds;
- the toolchain is not a proprietary black box: it is the official Arm GNU Toolchain from
  the ophub release; `install.sh` pins its SHA‑256
  (`995f738fb1497dc463c2cf8e86084a89241f8bd13c5660bbde2809bfc274c953`);
- the offline archive contains the same toolchain and sources; its SHA‑256 is given above;
- sources and `install.sh` can be read, compared with `git diff`, and built independently.

See [SECURITY.md](SECURITY.md) for the full binary inventory and trust boundaries.

## Repository layout

```
install.sh                 build/install: toolchain -> make -> .ko -> modprobe
driver/vmac/               Wi‑Fi MAC/HAL/PHY/rate control, cfg80211
driver/common/             chip register headers
driver/firmware/           generic RF tables
driver/bt/                 Bluetooth: hci_uart_aml, bluez‑alsa, firmware
driver/local_ap_scripts/   start_ap.sh, bt-audio.sh, ap-*.conf, etc.
docs/PORT-6.18.66.md       what changed and how it was verified
docs/README-legacy-en.md   original v2.4 description (EN)
LICENSE                    GPL‑2.0
```

`toolchain/` is not stored in git (it is in `.gitignore`); it exists only in the offline
archive in Releases.

## Credits

Based on [Aexe-Software/W522A-Driver-Linux](https://github.com/Aexe-Software/W522A-Driver-Linux)
and the original Amlogic `aml-w1` code. Porting hints for 6.18 came from
[thanhnhu/wifi-amlogic-w1](https://github.com/thanhnhu/wifi-amlogic-w1). Toolchain from
[ophub/kernel releases](https://github.com/ophub/kernel/releases/tag/toolchain).
Bluetooth audio uses [bluez‑alsa](https://github.com/arkq/bluez-alsa).
Firmware and parts of the code are © Amlogic; see the original notices.
