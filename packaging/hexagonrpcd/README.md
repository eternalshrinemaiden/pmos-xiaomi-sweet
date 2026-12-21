# Patched hexagonrpcd for writable sensor registry

These patches are applied by `scripts/setup-hexagonrpcd.sh` to
`linux-msm/hexagonrpc` commit `9f987970f9bc3e72081b7966a1f4e766ce6af6f7`
(a superset of v0.4.0 with the `apps_std_fwrite` work from PR #21).

They add read/write support to hexagonfs, a `-P DIR` writable sensor-registry
override, a larger listener buffer, `apps_std_frename`, and non-fatal handling
of unsupported FastRPC calls. Together with mounting `/mnt/vendor/persist` at
`/mnt/vendor/persist` and pointing `hexagonrpcd-adsp-rootpd`/`-sensorspd` at the
real registry, this lets the ADSP complete `SNS_REG_INIT`; without it the
`sensor_process` PD watchdog fires ~53 s after boot and, with WCD9375/SoundWire
active, the sound card cannot re-probe until reboot. In addition, `sensorspd`
must attach to the sensor PD after `rootpd` has completed `INIT_ATTACH`
(`wait-rootpd.conf`: `After=hexagonrpcd-adsp-rootpd.service` and
`ExecStartPre=/bin/sleep 1`), otherwise the ADSP sensor initialization stalls in
about half of boots.

The patches originate from `woodyst/surya-pmos` (`packages/hexagonrpcd`,
patches 0001–0006) and apply to GPL-3.0-or-later `hexagonrpc`; they are
distributed under **GPL-3.0-or-later**, not the MIT license of the scripts and
documentation around them. See the upstream project:
https://github.com/linux-msm/hexagonrpc
