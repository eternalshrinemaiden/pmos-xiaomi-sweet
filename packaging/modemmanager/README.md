# Patched ModemManager for dual-SIM slot switching on xiaomi-sweet

The patch in this directory applies to `ModemManager` commit
`fcc9d19` (package version `1.25.95_git20260527-r1`) and is built into
`/usr/sbin/ModemManager` on the phone (source/build trees left at
`/home/user/mm-fix` and `/home/user/mm-build`, backup of the previous binary in
`/home/user/mm-backup/`).

What it fixes:

1. **Primary slot selection with DSDS slot status.** Some QMI firmwares report
   every physical slot as active, including an empty slot. Prefer the first
   active slot that actually has an ICCID when loading SIM slots.
2. **Switching the primary slot when both slots are active.** During
   `UIM Switch Slot`, use the active logical slot 1 (primary GW) as the source
   logical slot instead of the last active slot, otherwise `SetPrimarySimSlot`
   is mistaken for "already in the requested slot".
3. **Re-select the USIM provisioning session after switching.** `UIM Switch
   Slot` clears the modem's provisioning sessions on this firmware, leaving
   `GW primary session index unknown` / `UIM Uninitialized`. After the switch,
   the modem's USIM application on the new slot is selected as the
   `primary-gw-provisioning` session via `UIM Change Provisioning Session`
   (the same thing `msm-modem-uim-selection` does at boot, which otherwise only
   runs once before ModemManager starts). The selection is retried for up to
   15 seconds because the card status can briefly contain stale or
   not-yet-detected data right after the switch.

With these changes `mmcli -m any --set-primary-sim-slot=1|2` (and the
"Primary SIM Slot" selector in GNOME Settings) switches between the two SIMs
without rebooting. Both SIM slots remain listed as SimSlots; ModemManager still
exposes only the active/primary SIM's registration and data connection (no
simultaneous DSDS in ModemManager).

Reproduce the build on the phone (requires the build dependencies listed in
the package, e.g. `meson samurai glib-dev libqmi-dev libmbim-dev polkit-dev
libgudev-dev systemd-dev`):

```sh
tar -xzf mm-fix.tar.gz -C /home/user/mm-fix
cd /home/user/mm-fix
meson setup /home/user/mm-build --prefix=/usr --libdir=lib \
  --sysconfdir=/etc --localstatedir=/var -Dudevdir=/usr/lib/udev \
  -Dintrospection=false -Dman=false -Dtests=false -Dexamples=false \
  -Dbash_completion=false
ninja -C /home/user/mm-build -j6 src/ModemManager
sudo install -m 755 /home/user/mm-build/src/ModemManager /usr/sbin/ModemManager
sudo systemctl restart ModemManager
```

Note that the phone also has `/usr/libexec/msm-modem-uim-selection`, which
selects the USIM on the currently active slot when ModemManager starts (via
`RequiredBy=ModemManager.service`); the patch makes the equivalent selection
after a runtime slot switch as well.
