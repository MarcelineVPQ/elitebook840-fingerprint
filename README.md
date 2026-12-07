# EliteBook Fingerprint on Linux (Synaptics `06cb:00e9` / `06cb:00f0`)

Getting the **Synaptics "PurePrint" HP 110 fingerprint sensors** (`06cb:00e9` on
**HP EliteBook x360 1030 G7**, and `06cb:00f0` on **HP EliteBook 840/845 G8**)
working on Linux with `fprintd`, desktop settings, lock screen, and `sudo`.

---

## TL;DR — current status

| Track | Status |
|---|---|
| **USB autosuspend fix** (sensor kept getting put to sleep) | ✅ **Working** — see [`scripts/99-fingerprint-no-autosuspend.rules`](scripts/99-fingerprint-no-autosuspend.rules) |
| **Actual enrollment via the open `libfprint` driver** | ❌ Dead end — this firmware needs a *secure* enroll the open driver can't do (`Enrollment failed (104)` = `BMKT_OUT_OF_MEMORY`) |
| **Running the real Windows driver via [synaTudor](https://github.com/Popax21/synaTudor)** | ✅ **Working end-to-end on `06cb:00e9`** (Ubuntu 24.04: `tudor_cli`, `fprintd`, GNOME/LightDM login, and `sudo`; `06cb:00f0` ready for re-testing with vendor DB2 storage & `EraseDatabase`→`CreateDatabase` fix) |

Full story: [`CHANGELOG.md`](CHANGELOG.md) · deep technical detail: [`docs/FINDINGS.md`](docs/FINDINGS.md) · credit to the projects that made this possible: [`docs/ACKNOWLEDGMENTS.md`](docs/ACKNOWLEDGMENTS.md).

---

## The devices

- **Sensors:** Synaptics FS7604 (`06cb:00e9`, EliteBook x360 1030 G7) and FS7605 (`06cb:00f0`, EliteBook 840/845 G8)
- **Class:** "Synaptics UWP WBDI" — a **secure / match-in-sensor** sensor (Windows Hello style), HP "110" driver (`sp111238.exe`)
- **Tested OS:** Ubuntu 24.04 LTS (`06cb:00e9` — `fprintd` + PAM working), Ubuntu 26.04 (initial `06cb:00f0` RE track)

Two independent on-sensor storage areas matter here:
- the **bmkt** DB the open libfprint driver sees (BIOS "fingerprint reset" clears this), and
- the **tudor DB2** secure store (126 user slots) the *secure* driver uses — **not** cleared by BIOS reset.

---

## Quick start

### 1. The autosuspend fix (independent, recommended regardless)
The sensor is put into USB autosuspend after 2 s; its first reply then comes back
garbled. Install the rule to keep it awake:
```bash
sudo cp scripts/99-fingerprint-no-autosuspend.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
```

### 2. Build the synaTudor HP-110 port
```bash
# install build deps (see setup.sh header), then:
./setup.sh
```
This clones synaTudor at the pinned base commit, applies [`patches/synaTudor-hp110.patch`](patches),
fetches the HP driver DLLs ([`scripts/fetch-hp-driver.sh`](scripts/fetch-hp-driver.sh)), and builds.

### 3. Install `fprintd` / `libfprint-2-tod1` integration (recommended)
```bash
./install-fprintd.sh
fprintd-enroll
fprintd-verify
sudo pam-auth-update   # enable "Fingerprint authentication"
```

### 4. Or run the standalone CLI test
```bash
sudo bash scripts/syna-cli.sh      # press 'y'; menu: e=enroll i=identify q=query w=wipe s=shutdown
```

---

## Repo layout

```
.
├── README.md                 # this file
├── CHANGELOG.md              # chronological account of the whole effort
├── setup.sh                  # reproduce the build from a clean checkout
├── install-fprintd.sh        # install libtudor_tod.so, tudor-host, udev/dbus/systemd units
├── patches/
│   ├── synaTudor-hp110.patch          # our port: HP "110" driver support + Win-API/DB2/TOD fixes
│   └── libfprint-synaptics-diag.patch # diagnostic patch used to prove root causes
├── scripts/
│   ├── 99-fingerprint-no-autosuspend.rules   # ✅ the working autosuspend fix
│   ├── fetch-hp-driver.sh     # download + extract the HP "110" DLLs (proprietary; not in git)
│   ├── syna-cli.sh            # run the synaTudor CLI against 06cb:00f0 / 06cb:00e9
│   └── fp-test.sh, fp-debug-on.sh, fp-debug-off.sh   # libfprint diagnostics
├── docs/
│   ├── FINDINGS.md            # deep technical findings
│   └── ACKNOWLEDGMENTS.md     # the upstream repos/drivers that got us here
└── work/   (git-ignored)      # live build tree (synaTudor clone + build + HP DLLs)
```

> **No proprietary binaries are committed.** The HP/Synaptics driver DLLs are
> fetched on demand from HP's public SoftPaq and live only under git-ignored `work/`.

---

## Notes on stale DB2 records (`06cb:00f0`)

Previously, `tudor_open` on `06cb:00f0` could hit `_GetCommonPropUsrObjId failed(118)`
during DB2 enumeration when vendor storage was not wired up and a stale record existed
on-sensor. This update wires up `synaFpAdapter110.dll`'s native
`WbioQueryStorageInterface` (`OpenDatabase`, `EraseDatabase` → `CreateDatabase`,
`DeleteRecord`) and full `libfprint-tod` support, tested end-to-end on `06cb:00e9`
and ready for `06cb:00f0` verification.

## Credits

Built entirely on the shoulders of open-source RE work — see
[`docs/ACKNOWLEDGMENTS.md`](docs/ACKNOWLEDGMENTS.md). Especially
**[Popax21/synaTudor](https://github.com/Popax21/synaTudor)** (the driver-relinking
framework) and **[uunicorn](https://github.com/uunicorn/synaWudfBioUsb-sandbox)**.
