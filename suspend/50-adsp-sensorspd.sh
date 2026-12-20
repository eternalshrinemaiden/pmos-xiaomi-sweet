#!/bin/sh
# Restart hexagonrpcd-adsp-sensorspd after systemd suspend.
#
# The unit declares Conflicts=suspend.target and is stopped before suspend,
# but nothing starts it again on resume. Start it outside the suspend
# transaction from a transient timer (a direct systemctl start from the hook
# is blocked by the suspend transaction). systemd-sleep in this build reads
# hooks from /usr/lib/systemd/system-sleep.
case "$1" in
  post)
    systemd-run --on-active=5 --collect --unit=rearm-adsp-sensorspd \
        systemctl start hexagonrpcd-adsp-sensorspd >/dev/null 2>&1
    ;;
esac
exit 0
