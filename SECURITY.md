**English** | [Русский](SECURITY.ru.md)

# Security and trust boundaries

This is a small open-source kernel module built from source. A "100% virus-free"
guarantee is impossible for any code; this file describes exactly what is in the
repository so it can be verified.

## Repository contents

- driver source code and `install.sh` (GPL‑2.0, see `LICENSE`);
- original binary components inherited from the upstream repository:
  - `driver/bt/firmware/aml_w155s2_bt_uart.bin` — Amlogic Bluetooth firmware;
  - prebuilt bluealsa executables (`bluealsa`, `bluealsa-aplay`, `bluealsa-cli`) and two
    bluealsa ALSA plugin `.so` files in `driver/bt/prebuilt/`;
  - `driver/bt/prebuilt/usr/share/man/man7/bluealsa-plugins.7.gz` — man page;
  - `driver/meson-sm1-x96-max-plus-w100-v2.1.dtb` — board DTB;
- RF tables `driver/vmac/aml_wifi_rf_*.txt` and `driver/firmware/*.txt` — text
  calibration data;
- **no** prebuilt `vlsicomm.ko` / `aml_sdio.ko` for 6.18.66 — they are built locally.

## Toolchain

If `gcc-15` is missing, `install.sh` downloads the official Arm GNU Toolchain 15.3
(aarch64) from the `ophub/kernel` release and verifies its SHA‑256:

`995f738fb1497dc463c2cf8e86084a89241f8bd13c5660bbde2809bfc274c953`

The offline release archive contains the same toolchain; the installer checks its hash
before extraction. The archive's own SHA‑256 is published in the release description,
`SHA256SUMS` and the README.

## How to verify yourself

```bash
sha256sum W522A-Driver-Linux-k6.18.66-offline.tar.gz
git log --oneline
git diff a438995 -- driver install.sh
bash -n install.sh
```

After the build you can inspect `modinfo`, load the module and review `dmesg`.
If you do not need Bluetooth audio, the binary bluealsa ALSA plugins can simply be
unused; the driver installer does not load them.

## Reporting issues

Open an Issue in the repository with your board, kernel version and command output.
Do not attach passwords, tokens, or private keys.
