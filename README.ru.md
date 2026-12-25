[English](README.md) | **Русский**

# W522A / W155S1 Wi‑Fi driver для X96 Max Plus 100W на Linux 6.18.66

Открытый порт SDIO‑драйвера Amlogic **aml-w1** для комбо‑чипа **Amlogic W155S1 / W522A**
(Fn‑Link K255B‑SR, 1T1R 802.11ac + Bluetooth) на mainline‑ядро Armbian от ophub.

Проверенная конфигурация: **X96 Max Plus 100W (S905X3 / SM1), Armbian 26.11.0 noble,
ядро 6.18.66-ophub, aarch64, GCC 15.3.1**.

> Это самостоятельная сборка поверх
> [Aexe-Software/W522A-Driver-Linux](https://github.com/Aexe-Software/W522A-Driver-Linux) v2.4.
> Она добавляет сборку под ядро 6.18.66 и офлайн‑установку. Wi‑Fi/BT‑исправления v2.4 из
> исходного репозитория сохранены; оригинальное подробное описание — в
> [docs/README-legacy-en.md](docs/README-legacy-en.md).

## Для какой платы

| | |
|---|---|
| Плата | X96 Max Plus 100W; Amlogic S905X3 / SM1, 4 ГБ RAM, 32 ГБ eMMC |
| Wi‑Fi | Amlogic W155S1 / W522A (Fn‑Link K255B‑SR), SDIO |
| ОС | Armbian 26.11.0 noble (ophub), aarch64 |
| Ядро | 6.18.66-ophub; нужны заголовки `/lib/modules/$(uname -r)/build` |
| Тулчейн | Arm GNU Toolchain 15.3 (aarch64), GCC 15.3.1 |

**Не для X96 Max Plus Ultra (S905X4 / SC2, W150S1).** У Ultra другой SoC и другой
пакет поддержки ядра/драйвера. Не используйте этот DTB/модуль на Ultra и наоборот.

> **Уточнение по названию.** В исходном README (Aexe-Software) плата названа «W100»;
> заводской маркировки W100 на плате нет, это перестановка от «100W». Проверенный
> экземпляр — **X96 Max Plus 100W**: QC-наклейка `F0311 9001 QCPASS 4+32+W522A`,
> плата `Q5X3_141 V4.1 20112`, SoC S905X3, 4 ГБ RAM, Samsung eMMC 32 ГБ,
> Wi‑Fi модуль Fn‑Link K255B‑SR (Amlogic W522A / W155S1), Ethernet только 10/100 Мбит/с.
> В Armbian от ophub он запущен с профилем **`X96-Max+_A100`** и DTB
> `meson-sm1-x96-max-plus-a100.dtb`, поэтому `model` в device tree — `X96 MAX+ A100`.
> Это не делает Wi‑Fi модуль другим: у типового A100 в базе ophub указан AM7256, а у
> этого экземпляра — W522A. На 2101W стоит JL2101 и 1 Гбит/с — наш экземпляр это не он.

## Что проверено

- `sudo ./install.sh build` завершается с кодом **0**;
- собираются и устанавливаются `vlsicomm.ko` и `aml_sdio.ko`;
- `modinfo`: `vermagic: 6.18.66-ophub SMP preempt mod_unload aarch64`;
- после загрузки создаётся интерфейс `w522a` (тип managed), `lsmod` показывает `vlsicomm`
  и `aml_sdio`;
- `iw dev w522a scan dump` на этой плате возвращал список Wi‑Fi сетей;
- в `dmesg` после загрузки нет `Oops`, `BUG`, `Call trace`.

**Ограничение проверки:** для 6.18.66 проверены сборка, загрузка модуля, создание
интерфейса и сканирование. Режимы AP/STA «под нагрузкой» и Bluetooth на 6.18.66 отдельно
не перепроверялись. Подробности — в [docs/PORT-6.18.66.ru.md](docs/PORT-6.18.66.ru.md).

## Что изменено для 6.18.66

- обновлены сигнатуры `cfg80211_ops`: `wireless_dev` в key/station‑колбэках,
  `enum nl80211_key_type`, `net_device` для `start_ap`/`stop_ap`/`change_beacon`,
  `mgmt_tx` с `cookie` по значению, `remain_on_channel` с `rx_addr`;
- `cfg80211_new_sta()`/`cfg80211_del_sta()` получают `wireless_dev`;
- API таймеров: `timer_delete()`/`timer_delete_sync()`, `hrtimer_setup()`;
- локальная функция `michael_mic()` переименована в `w522a_michael_mic()`, чтобы
  не конфликтовать с функцией ядра из `<linux/ieee80211.h>`;
- исправлены незавершённые ручные правки прошлых попыток портирования
  (`dev`/`ndev`/`wdev`, `*cookie`);
- `install.sh` больше не полагается на отсутствующий в Ubuntu Noble пакет `gcc-15`:
  при его отсутствии ставит официальный aarch64‑тулчейн ophub в `/usr/local/toolchain`,
  проверяя SHA‑256, и создаёт `/usr/local/bin/gcc-15`;
- есть офлайн‑режим: если рядом лежит `toolchain/arm-gnu-toolchain-15.3.rel2-aarch64-aarch64-none-linux-gnu.tar.xz`,
  скрипт использует его **без сети**.

## Установка

### Вариант 1: из исходников (нужен интернет только при отсутствии тулчейна)

```bash
git clone https://github.com/ZlojMuzhik/W522A-Driver-Linux-6.18.git W522A-Driver-Linux
cd W522A-Driver-Linux
sudo ./install.sh build
```

Если `gcc-15` нет, `install.sh` скачает официальный
[Arm GNU Toolchain 15.3 от ophub](https://github.com/ophub/kernel/releases/download/toolchain/arm-gnu-toolchain-15.3.rel2-aarch64-aarch64-none-linux-gnu.tar.xz)
с проверкой SHA‑256. Нужны установленные `make`, `tar`, `xz`, `sha256sum`,
`curl` или `wget`; на проверенном образе Armbian они уже есть.

### Вариант 2: офлайн‑архив из Releases

В релизе лежит **`W522A-Driver-Linux-k6.18.66-offline.tar.gz`** — исходники вместе с
тулчейном. [Скачать архив](https://github.com/ZlojMuzhik/W522A-Driver-Linux-6.18/releases/latest/download/W522A-Driver-Linux-k6.18.66-offline.tar.gz). Интернет не нужен:

```bash
tar -xzf W522A-Driver-Linux-k6.18.66-offline.tar.gz -C /root/
cd /root/W522A-Driver-Linux
sudo ./install.sh build
```

SHA‑256 офлайн‑архива:
`00cbc68dc16ea49ef334c1cd817b4d8b9139cb322fe607602dc59f6768aaa75a`
(также в файле [SHA256SUMS](SHA256SUMS) и описании релиза).

### После установки

Драйвер прописывается в автозагрузку (`/etc/modules-load.d/w522a.conf`), модули
ставятся в `/lib/modules/6.18.66-ophub/kernel/drivers/net/wireless/aml-w1/`.
При обновлении ядра драйвер нужно пересобрать под новые заголовки.

> **Не делайте `rmmod vlsicomm` на работающей системе.** У драйвера небезопасная
> очистка потоков — возможен kernel Oops. Для перезагрузки модуля перезагрузите приставку.

## RF‑таблицы и конфиги

Драйвер запрашивает RF‑таблицу через `request_firmware()` из `/lib/firmware/aml/`.
В проверенном образе Armbian от ophub уже есть `/lib/firmware/aml/` с таблицами W1
(включая `aml_wifi_rf_0333.txt`, `aml_wifi_rf_fn_link.txt`, `aml_wifi_rf.txt`).
Если их нет, нужные таблицы можно взять в `driver/firmware/` (общие) или
`driver/vmac/aml_wifi_rf_*.txt`.

`install.sh` сейчас **не копирует** конфиги: пути `config/`, `firmware/`, `scripts/`
в верхнем уровне отсутствуют в этом дереве. Драйвер работает в CONFIG‑LESS режиме на
встроенных значениях. Для ручной настройки положите `aml_wifi_drv_cfg_*.conf` из
`driver/vmac/` в `/etc/aml-wifi/` и перезагрузите приставку.

## Безопасность и прозрачность

Я не могу дать формальную гарантию «100% без вирусов» — её не даёт никто. Но здесь
нет непрозрачного установщика или готового `.ko` от неизвестного автора:

- драйвер собирается на приставке из открытых исходников (GPL‑2.0, см. [LICENSE](LICENSE));
- в git **нет предсобранных `.ko`** для 6.18.66 — `vlsicomm.ko` и `aml_sdio.ko`
  создаются локально из кода;
- в исходном репозитории остаются оригинальные бинарные компоненты из upstream:
  прошивка Bluetooth `driver/bt/firmware/aml_w155s2_bt_uart.bin`, предсобранные
  bluealsa (`bluealsa`, `bluealsa-aplay`, `bluealsa-cli`), два ALSA‑плагина bluealsa
  и man‑страница в `driver/bt/prebuilt/`, а также DTB устройства
  `driver/meson-sm1-x96-max-plus-w100-v2.1.dtb`. Это не наши сборки;
- тулчейн не является проприетарным «чёрным ящиком»: это официальный Arm GNU
  Toolchain с релиза ophub; прямо в `install.sh` закреплён его SHA‑256
  (`995f738fb1497dc463c2cf8e86084a89241f8bd13c5660bbde2809bfc274c953`);
- офлайн‑архив — тот же тулчейн и исходники; его SHA‑256 указан выше;
- исходники и `install.sh` можно прочитать, сравнить `git diff` и собрать самостоятельно.

## Файлы

```
install.sh                 сборка/установка: toolchain -> make -> .ko -> modprobe
driver/vmac/               Wi‑Fi MAC/HAL/PHY/rate control, cfg80211
driver/common/             регистры чипа
driver/firmware/           общие RF‑таблицы
driver/bt/                 Bluetooth: hci_uart_aml, bluez‑alsa, firmware
driver/local_ap_scripts/   start_ap.sh, bt-audio.sh, ap-*.conf и т. п.
docs/PORT-6.18.66.md       что именно пришлось менять и как проверялось
docs/README-legacy-en.md   оригинальное описание v2.4 (EN)
LICENSE                    GPL‑2.0
```

`toolchain/` в git не хранится (добавлен в `.gitignore`); он есть только в офлайн‑архиве
из Releases.

## Благодарности

Основа — [Aexe-Software/W522A-Driver-Linux](https://github.com/Aexe-Software/W522A-Driver-Linux)
и исходный код Amlogic `aml-w1`. Полезные сведения о портировании под 6.18 —
[thanhnhu/wifi-amlogic-w1](https://github.com/thanhnhu/wifi-amlogic-w1). Тулчейн —
[ophub/kernel releases](https://github.com/ophub/kernel/releases/tag/toolchain).
Bluetooth‑аудио использует [bluez‑alsa](https://github.com/arkq/bluez-alsa).
Прошивки и часть кода — собственность Amlogic; см. оригинальные уведомления.
