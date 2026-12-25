**English** | [Русский](PORT-6.18.66.ru.md)

# Porting the W522A driver to kernel 6.18.66-ophub

Tested on:

- X96 Max Plus 100W board (Amlogic S905X3 / SM1, 4 GB RAM, 32 GB eMMC),
  Armbian profile `X96-Max+_A100`, DTB `meson-sm1-x96-max-plus-a100.dtb`;
- Armbian 26.11.0 noble from ophub, `uname -r` = `6.18.66-ophub`, `aarch64`;
- GCC 15.3.1 (Arm GNU Toolchain 15.3.Rel2, aarch64‑aarch64‑none‑linux‑gnu);
- source repository: `Aexe-Software/W522A-Driver-Linux`, branch `main`, commit
  `a438995` (v2.4), plus uncommitted edits that were already on the box before the port.

## Why it did not build

The original driver targeted kernel 6.12.81-ophub. The installed 6.18.66-ophub headers
contain changed internal Linux APIs used by the driver. The first build produced 21
errors in `driver/vmac/wifi_cfg80211.c`; after fixing those, further `.h`/`.c`
incompatibilities surfaced (timers, hrtimer, a function-name collision).

### cfg80211

- `cfg80211_ops.add_key/get_key/del_key` now take `struct wireless_dev *`,
  `int link_id`, `u8 key_index`, and **`enum nl80211_key_type`** instead of
  `bool pairwise`. In the code, `pairwise` is derived as
  `key_type == NL80211_KEYTYPE_PAIRWISE`.
- `start_ap`, `stop_ap`, and `change_beacon` take `struct net_device *` again.
- `add_station/del_station/change_station/get_station/dump_station` take
  `struct wireless_dev *`.
- `set_default_mgmt_key()` — `(wiphy, wdev, link_id, key_idx)`.
- `remain_on_channel()` takes `u64 cookie` and an additional `const u8 *rx_addr`.
- `mgmt_tx()` takes **`u64 cookie` by value**: cfg80211 assigns the cookie, and the driver
  passes that value back to `cfg80211_mgmt_tx_status()`; it no longer dereferences or
  assigns the cookie.
- `cfg80211_new_sta()` and `cfg80211_del_sta()` take `wireless_dev`.
- `set_tx_power`/`get_tx_power`/`set_antenna`/`get_antenna`/`set_wiphy_params`/
  `set_monitor_channel` had already been partially adapted for 6.18 in the starting
  tree; those changes are preserved.

### Timers and names

- `del_timer()`/`del_timer_sync()` replaced with `timer_delete()`/`timer_delete_sync()`
  (through `OS_CANCEL_TIMER*` in `wifi_drv_timer.h`) for kernel 6.16+.
- `hrtimer_init()` + `.function = ...` replaced with `hrtimer_setup()` in
  `wifi_mac_if.c`, `wifi_mac_scan.c`, and `wifi_sdio.c`.
- the local `michael_mic()` in `wifi_mac_encrypt.c` was renamed to
  `w522a_michael_mic()`, because the kernel now declares `michael_mic()` with a
  different prototype in `<linux/ieee80211.h>`.

### Build and installation

- `install.sh` builds from `driver/` and no longer depends on the `source -> driver`
  symlink.
- Ubuntu Noble has no apt package `gcc-15`; the old `ensure_gcc15()` failed with
  `E: Unable to locate package gcc-15`. The script now:
  - uses an already installed `gcc-15` if available;
  - otherwise looks for a local archive at `toolchain/<name>.tar.xz` (offline);
  - otherwise downloads the official aarch64 toolchain from ophub with a pinned SHA‑256;
  - unpacks it to `/usr/local/toolchain` and creates the wrapper `/usr/local/bin/gcc-15`.
- `toolchain/` is excluded from git and is attached to the release both inside the
  offline archive and as a separate tarball.
- `make clean` (kbuild) removes the tracked DTB from the working tree; that is normal
  kbuild behaviour. The DTB can be restored afterwards with `git checkout -- <file>`.

## Reproduced verification

On the box:

```text
$ sudo ./install.sh build
[w522a] gcc-15 present.
[w522a] Building driver with gcc-15 ...
[w522a] Build OK. Installing...
[w522a] vlsicomm loaded. Interface:
w522a   DORMANT ... <NO-CARRIER,BROADCAST,MULTICAST,UP,LOWER_UP>
[w522a] Done (built from source).
```

Additional checks:

```text
$ lsmod | grep -E '^(vlsicomm|aml_sdio)'
vlsicomm ...
aml_sdio ... 1 vlsicomm
$ modinfo .../vlsicomm.ko | grep vermagic
vermagic: 6.18.66-ophub SMP preempt mod_unload aarch64
$ iw dev
phy#0
        Interface w522a
                type managed
$ iw dev w522a scan dump
BSS ... (networks found)
```

There are no `Oops/BUG/Call trace` messages in `dmesg` after loading. The only modpost
message during the build is `missing MODULE_DESCRIPTION() in vlsicomm.o`; it is not an
error.

## Not verified by this port

- a full STA connection and stability under load on 6.18.66;
- AP mode, hostapd, 5 GHz VHT80, 2.4 GHz HT40;
- Bluetooth A2DP and Wi‑Fi ↔ BT radio switching.

These are described as working in the original v2.4 for 6.12.81-ophub (see
`docs/README-legacy-en.md`) and were not re-tested under 6.18.66 as part of this port.
Treat them as experimental until verified on your own box.

## Known quirks of the current tree

- `install.sh` contains `install_configs()`, but the top-level `config/`, `firmware/`, and
  `scripts/` directories are absent, so configs/RF tables are not actually copied. The
  ophub image already has tables in `/lib/firmware/aml/`, so the driver loads in
  CONFIG‑LESS mode on built-in values. The manual locations are `driver/vmac/` and
  `driver/local_ap_scripts/`.
- `./install.sh prebuilt` is not used: there are no prebuilt modules for 6.18.66 in this tree.
