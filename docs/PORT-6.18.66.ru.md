[English](PORT-6.18.66.md) | **Русский**

# Порт драйвера W522A под ядро 6.18.66-ophub

Проверено на:

- плата X96 Max Plus 100W (Amlogic S905X3 / SM1, 4 ГБ RAM, 32 ГБ eMMC),
  профиль Armbian `X96-Max+_A100`, DTB `meson-sm1-x96-max-plus-a100.dtb`;
- Armbian 26.11.0 noble от ophub, `uname -r` = `6.18.66-ophub`, `aarch64`;
- GCC 15.3.1 (Arm GNU Toolchain 15.3.Rel2, aarch64‑aarch64‑none‑linux‑gnu);
- исходный репозиторий: `Aexe-Software/W522A-Driver-Linux`, ветка `main`, коммит
  `a438995` (v2.4), плюс незакоммиченные правки, которые были на приставке до порта.

## Почему не собиралось

Исходный драйвер был рассчитан на ядро 6.12.81-ophub. В установленных заголовках
6.18.66-ophub изменились внутренние API Linux, которые использует драйвер. Первая
сборка давала 21 ошибку в `driver/vmac/wifi_cfg80211.c`; после их устранения
проявились ещё несовместимости `.h`/`.c` (таймеры, hrtimer, конфликт имени функции).

### cfg80211

- `cfg80211_ops.add_key/get_key/del_key` теперь принимают `struct wireless_dev *`,
  `int link_id`, `u8 key_index` и **`enum nl80211_key_type`** вместо `bool pairwise`.
  В коде `pairwise` вычисляется как `key_type == NL80211_KEYTYPE_PAIRWISE`.
- `start_ap`, `stop_ap`, `change_beacon` снова получают `struct net_device *`.
- `add_station/del_station/change_station/get_station/dump_station` получают
  `struct wireless_dev *`.
- `set_default_mgmt_key()` — `(wiphy, wdev, link_id, key_idx)`.
- `remain_on_channel()` получает `u64 cookie` и дополнительный `const u8 *rx_addr`.
- `mgmt_tx()` получает **`u64 cookie` по значению**: cfg80211 сам выдаёт cookie,
  драйвер передаёт это значение обратно в `cfg80211_mgmt_tx_status()` и больше не
  разыменовывает `cookie` и не присваивает его.
- `cfg80211_new_sta()` и `cfg80211_del_sta()` получают `wireless_dev`.
- `set_tx_power`/`get_tx_power`/`set_antenna`/`get_antenna`/`set_wiphy_params`/
  `set_monitor_channel` уже были частично адаптированы в исходнике под 6.18
  (в старой ветке); эти правки сохранены.

### Таймеры и имена

- `del_timer()`/`del_timer_sync()` заменены на `timer_delete()`/`timer_delete_sync()`
  (через `OS_CANCEL_TIMER*` в `wifi_drv_timer.h`) для ядра 6.16+.
- `hrtimer_init()` + `.function = ...` заменены на `hrtimer_setup()` в
  `wifi_mac_if.c`, `wifi_mac_scan.c`, `wifi_sdio.c`.
- локальная `michael_mic()` в `wifi_mac_encrypt.c` переименована в
  `w522a_michael_mic()`, потому что ядро теперь объявляет `michael_mic()` с другим
  прототипом в `<linux/ieee80211.h>`.

### Сборка и установка

- `install.sh` собирает из `driver/` и больше не зависит от симлинка `source -> driver`.
- В Ubuntu Noble нет apt‑пакета `gcc-15`; прежний `ensure_gcc15()` падал на
  `E: Unable to locate package gcc-15`. Теперь скрипт:
  - использует уже установленный `gcc-15`, если он есть;
  - иначе ищет локальный архив в `toolchain/<имя>.tar.xz` (офлайн);
  - иначе скачивает официальный aarch64‑тулчейн ophub с фиксированным SHA‑256;
  - распаковывает его в `/usr/local/toolchain` и создаёт обёртку `/usr/local/bin/gcc-15`.
- `toolchain/` исключён из git и приложен к релизу как внутри офлайн‑архива, так и
  отдельным `.tar.xz`.
- `make clean` (kbuild) удаляет отслеживаемый DTB из рабочего дерева; это штатное
  поведение kbuild. После сборки DTB можно вернуть через `git checkout -- <файл>`.

## Воспроизведённая проверка

На приставке:

```text
$ sudo ./install.sh build
[w522a] gcc-15 present.
[w522a] Building driver with gcc-15 ...
[w522a] Build OK. Installing...
[w522a] vlsicomm loaded. Interface:
w522a   DORMANT ... <NO-CARRIER,BROADCAST,MULTICAST,UP,LOWER_UP>
[w522a] Done (built from source).
```

Дополнительно:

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
BSS ... (сети найдены)
```

В `dmesg` после загрузки нет `Oops/BUG/Call trace`. Единственное сообщение modpost
при сборке — `missing MODULE_DESCRIPTION() in vlsicomm.o`; оно не является ошибкой.

## Что этим портом не проверялось

- полноценное подключение STA и стабильность под нагрузкой на 6.18.66;
- AP‑режим, hostapd, 5 ГГц VHT80, 2.4 ГГц HT40;
- Bluetooth A2DP и переключение радио Wi‑Fi ↔ BT.

Эти вещи описаны как рабочие в исходном v2.4 для 6.12.81-ophub (см.
`docs/README-legacy-en.md`) и не перепроверялись под 6.18.66 в рамках этого порта.
Считайте их экспериментальными, пока не проверены на конкретной приставке.

## Известные особенности текущего дерева

- `install.sh` содержит `install_configs()`, но пути `config/`, `firmware/`, `scripts/`
  в корне отсутствуют; реально конфиги/RF‑таблицы не копируются. В образе ophub
  `/lib/firmware/aml/` уже содержит таблицы, поэтому драйвер загружается в CONFIG‑LESS
  режиме на встроенных значениях. Ручные пути — в `driver/vmac/` и `driver/local_ap_scripts/`.
- `./install.sh prebuilt` не используется: готовых модулей для 6.18.66 в дереве нет.
