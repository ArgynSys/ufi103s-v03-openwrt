# UFI103S v03 — OpenWrt 25.12.6-r10 Notes & Setup

Field notes, hardware findings, and a post-flash setup script for running [`akbar-npj/msm8916-openwrt`](https://github.com/akbar-npj/msm8916-openwrt) (`yiming-uz801v3`, `v25.12.6-r10`, Linux `6.12.112`) on a **UFI103S v03** (Qualcomm Snapdragon 410 / MSM8916) 4G USB stick.

> [!NOTE]
> This repository contains **only documentation and scripts** — no firmware binaries or device-unique radio/calibration dumps (`fsc`, `fsg`, `modem`, `modemst1`, `modemst2`, `persist`, `sec`). Always back up your own partitions via EDL before flashing.

## Hardware & Software

| Item | Details |
| :--- | :--- |
| Hardware | **UFI103S v03** (MSM8916 / WCN3620) |
| OpenWrt image | `yiming-uz801v3` `v25.12.6-r10` (`r33311-981c978eff`), Linux `6.12.112` |
| Baseband firmware | `UFI103_CT_V5_OVERSEA 20240202  1  [Apr 12 2016 01:00:00]` |
| eMMC | `7,634,944` sectors in Linux (`0x738000` / `7,569,408` reported by EDL firehose) |
| RAM | ~390 MiB usable + 190 MiB zram swap |
| Default LAN / LuCI | `192.168.8.1` (USB NCM + Wi-Fi AP) |
| USB Serial console | `/dev/ttyACM0` (`115200`) |

## Feature Status

| Feature | Status | Notes |
| :--- | :---: | :--- |
| 4G LTE data (`wwan0`) | Working | Tested on TELE2 RU (`25020`), auto-starts cleanly across reboots (~72–102 ms, 0% loss) |
| Wi-Fi (WCN3620) | Working | AP + STA, WPA2 |
| Bluetooth 4.1 (`hci0` SMD) | Working | Unlike `uz801 v3`, **UFI103S v03 has a working BT antenna** (BlueZ 5.83, scans nearby devices at `-70 dBm`) |
| USB Gadget (NCM + ACM) | Working | `1d6b:0104` |
| Asterisk / PJSIP + cellular voice | Working | Incoming & outgoing calls work end-to-end with audio via MicroSIP (`100` / `101`, UDP `5060`) over CSFB (LTE → UMTS → LTE) |
| Sound card (`msm8916-voice`) | Working | Enabled by patching `msm8916-ufi-voice.dtsi` into the `boot.img` DTB (`apr` + `sound@7702000` + `bt-sco-codec`) |
| Native VoLTE (IMS) | Partial | With `eu/ee/commerci` (`ims_hybrid_enable=1`) active in PDC, modem connects to `imsdcm` (`msg 0x23`), but does not send `0x20` yet (`ims: not-registered`) |
| `sim-hotplug` | Disabled | Reports `no sim_hotplug line on this board` under the `uz801-v3` DTS |
| `lcd-control` | Disabled | No LCD on this board |

## Issues Found & Fixed

1. **`qcom-carrier-autocfg-1.0.0-r15`** writes `init_epsbearer='default'` and `allowedmode='4g'` into `network.modem` (and re-applies them on reboot). Because `UFI103_CT_V5_OVERSEA` only exposes a single mode combination (`allowed: 4g; preferred: none`), `netifd` immediately tears down the modem interface:
   - `QMI protocol error (81): Couldn't modify profile: DS profile error: invalid-parameter-length`
   - `Cannot change modes: only one combination supported`
2. **`modem-bearer-watchdog`** repeatedly dropped the QMI port right after `wwan0` came up (`Cannot read from istream: connection broken`, `wwan0qmi0 no longer controllable, reprobing`, `wwan wwan0: port wwan0at0 disconnected`), with no `qcom-q6v5-mss` SSR crashes in `dmesg`.
3. **`ims-profile-setup`** skips setting `IMCN=1` (TLV `0x22=01`) and `PCSCF-via-PCO=1` (TLV `0x1f=01`) when an `ims` 3GPP WDS profile already exists.
4. **Cellular calls & `IncompatibleState` on `Gen_3GPP`:** the stock active `Gen_3GPP` MCFG profile lacks `/nv/item_files/ims/ims_hybrid_enable` and locks `Mode preference` to `lte`. Extracting the signed `image/modem_pr/mcfg/configs/mcfg_sw/generic/eu/ee/commerci/mcfg_sw.mbn` (`Commercial`, `0x2012203`, from the unit's own `modem.bin`) and activating it via PDC unlocks `cdma-1x, cdma-1xevdo, gsm, umts, lte`, enables hybrid IMS (`imsdcm` starts receiving `msg 0x23`), and fixes CSFB calls immediately.
5. **No sound card (`voicectl: no msm8916 sound card`):** the `yiming-uz801v3` `boot.img` DTB leaves `apr` and `sound@7702000` disabled (it does not include `msm8916-ufi-voice.dtsi`). All `q6voice` kernel modules are already installed and loaded; patching the DTB to include `msm8916-ufi-voice.dtsi` brings up `0 [msm8916voice]` and `/dev/snd/pcmC0D0..2` so `voicebridge` bridges call audio cleanly to Asterisk/SIP.

## Quick Post-Flash Setup

Copy [`setup-ufi103s.sh`](./setup-ufi103s.sh) to the stick (or pipe it over SSH) and run it with your carrier APN:

```sh
sh setup-ufi103s.sh --apn internet.tele2.ru
```

What the script does:
- Disables `modem-bearer-watchdog` and `qcom-carrier-autocfg`
- Configures `network.modem` (`iptype='ipv4'`, `auto='1'`, removes `allowedmode` and `init_epsbearer`) and brings up `modem`
- Disables `imsdcm` and `ims-profile-watch` to stop log spam (pass `--keep-ims` to leave them enabled)
- Ensures `bluetoothd` is enabled
- Switches LuCI theme to `bootstrap`
- Reminds you to set a `root` password with `passwd`

## Upstream Contributions

- [`akbar-npj/msm8916-openwrt#245`](https://github.com/akbar-npj/msm8916-openwrt/issues/245) — bug report for `qcom-carrier-autocfg` (`allowedmode='4g'` + `init_epsbearer='default'`), `modem-bearer-watchdog`, and VoLTE/IMS findings on `UFI103_CT_V5_OVERSEA`
- [`akbar-npj/msm8916-openwrt#185`](https://github.com/akbar-npj/msm8916-openwrt/issues/185#issuecomment-7881725489) — UFI103S v03 hardware test report (baseband, eMMC size, LTE, `ufi-voice` packages)
- [`akbar-npj/msm8916-openwrt#185`](https://github.com/akbar-npj/msm8916-openwrt/issues/185#issuecomment-7882049614) — confirmation that Bluetooth works on UFI103S v03

## License

[MIT](./LICENSE)
