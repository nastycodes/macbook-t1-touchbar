#!/bin/sh
# Which HID interfaces take-ibridge hands to apple-ibridge, on a made-up /sys.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
hid=$work/sys/bus/hid

setup() {
    rm -rf "$work/sys" "$work/loaded"
    mkdir -p "$hid/devices" "$hid/drivers/hid-sensor-hub" "$hid/drivers/hid-generic" "$hid/drivers/apple-ibridge-hid"
}
device() {
    mkdir -p "$hid/devices/$1"
    [ -z "${2:-}" ] || ln -s "../../drivers/$2" "$hid/devices/$1/driver"
}
printf '#!/bin/sh\necho "$@" >> %s/loaded\n' "$work" > "$work/modprobe"
printf '#!/bin/sh\nexit 1\n' > "$work/no-modprobe"
chmod +x "$work/modprobe" "$work/no-modprobe"
take() { T1_TEST_ROOT=$work T1_TEST_MODPROBE=$work/${load:-modprobe} sh debian/take-ibridge "$@"; }
is() {
    got=$(cat "$hid/drivers/$1" 2>/dev/null || true)
    [ "$got" = "$2" ] || { echo "$case: $1 has '$got', wanted '$2'" >&2; exit 1; }
}
TB=0003:05AC:8600.0003

case="the sensor driver has it"
setup; device $TB hid-sensor-hub; take $TB
is hid-sensor-hub/unbind $TB; is apple-ibridge-hid/bind $TB

case="apple-ibridge has it already"
setup; device $TB apple-ibridge-hid; take $TB
is apple-ibridge-hid/unbind ""; is apple-ibridge-hid/bind ""

case="nothing has it"
setup; device $TB; take
is apple-ibridge-hid/bind $TB

case="only the one asked for"
setup; device $TB hid-sensor-hub; device 0003:05AC:8600.0002 hid-generic; take $TB
is hid-generic/unbind ""; is apple-ibridge-hid/bind $TB

case="other devices, the T2's and the T1's own light sensor stay"
setup
device 0003:05AC:8302.0001 hid-generic
device 0003:1D6B:0302.0004 hid-sensor-hub
device 0003:046D:C52B.0005 hid-generic
take
is hid-generic/unbind ""; is hid-sensor-hub/unbind ""; is apple-ibridge-hid/bind ""
[ ! -e "$work/loaded" ] || { echo "$case: a driver was loaded" >&2; exit 1; }

case="no driver for this kernel"
setup; device $TB hid-sensor-hub; load=no-modprobe; take $TB
is hid-sensor-hub/unbind ""; is apple-ibridge-hid/bind ""
