#!/bin/sh
# One-time installer for the QS battery charging-limit toggle.
#
# Run once with:  sudo sh ~/Projects/labwc/install-battery-limit-helper.sh
#
# Installs:
#   /usr/local/libexec/set-battery-limit   root helper (whitelisted presets
#                                          full|balanced|saver only; writes
#                                          sysfs thresholds + TLP drop-in)
#   /etc/tlp.d/99-charge-limit.conf        persistent thresholds, initialized
#                                          from the CURRENT sysfs values so
#                                          installing changes nothing by itself
#   /etc/sudoers.d/<user>-battery-limit    passwordless sudo for exactly
#                                          `set-battery-limit full|balanced|saver`
#
# Afterwards the battery button in quick settings cycles the presets
# (Full 95-100% / Balanced 75-80% / Saver 55-60%) with no password prompt.
set -eu

if [ "$(id -u)" != "0" ]; then
  echo "Run with sudo: sudo sh $0" >&2
  exit 1
fi

TARGET_USER="${SUDO_USER:-glesas}"
BAT=/sys/class/power_supply/BAT0
cur_start=$(cat "$BAT/charge_control_start_threshold")
cur_stop=$(cat "$BAT/charge_control_end_threshold")

mkdir -p /usr/local/libexec /etc/tlp.d

cat > /usr/local/libexec/set-battery-limit <<'HELPER_EOF'
#!/bin/sh
# set-battery-limit full|balanced|saver — root helper for QS toggle.
set -eu
preset=${1:-}
case "$preset" in
  full)     start=95; stop=100 ;;
  balanced) start=75; stop=80 ;;
  saver)    start=55; stop=60 ;;
  *) echo "usage: $0 full|balanced|saver" >&2; exit 2 ;;
esac
BAT=/sys/class/power_supply/BAT0
cur_stop=$(cat "$BAT/charge_control_end_threshold")
# Kernel rejects start >= stop: widen stop first when raising the start.
if [ "$start" -ge "$cur_stop" ]; then
  printf %s 100 > "$BAT/charge_control_end_threshold"
fi
printf %s "$start" > "$BAT/charge_control_start_threshold"
printf %s "$stop" > "$BAT/charge_control_end_threshold"
mkdir -p /etc/tlp.d
cat > /etc/tlp.d/99-charge-limit.conf <<CONF_EOF
# Battery charging limits (preset: $preset) — managed by set-battery-limit.
# Both variable spellings written: TLP >=1.5 uses *_THRESHOLDS_BAT_0,
# older 00-base.conf used *_THRESH_BAT0 and is ignored by new TLP.
START_CHARGE_THRESHOLDS_BAT_0=$start
STOP_CHARGE_THRESHOLDS_BAT_0=$stop
START_CHARGE_THRESH_BAT0=$start
STOP_CHARGE_THRESH_BAT0=$stop
CONF_EOF
HELPER_EOF
chmod 0755 /usr/local/libexec/set-battery-limit

# Initial drop-in from current sysfs values (installing changes nothing).
cat > /etc/tlp.d/99-charge-limit.conf <<EOF2
# Battery charging limits — managed by set-battery-limit (QS toggle).
START_CHARGE_THRESHOLDS_BAT_0=$cur_start
STOP_CHARGE_THRESHOLDS_BAT_0=$cur_stop
START_CHARGE_THRESH_BAT0=$cur_start
STOP_CHARGE_THRESH_BAT0=$cur_stop
EOF2

SUDOERS_FILE="/etc/sudoers.d/$TARGET_USER-battery-limit"
cat > "$SUDOERS_FILE" <<EOF3
$TARGET_USER ALL=(root) NOPASSWD: /usr/local/libexec/set-battery-limit full, /usr/local/libexec/set-battery-limit balanced, /usr/local/libexec/set-battery-limit saver
EOF3
chmod 0440 "$SUDOERS_FILE"
if ! visudo -cf "$SUDOERS_FILE" >/dev/null; then
  echo "sudoers validation failed, removing $SUDOERS_FILE" >&2
  rm -f "$SUDOERS_FILE"
  exit 1
fi

echo "Installed set-battery-limit helper + sudoers rule for $TARGET_USER."
echo "Current thresholds unchanged ($cur_start-$cur_stop). Cycle presets from"
echo "the battery button in quick settings (click the battery % in the bar)."
