#!/bin/bash
# Run as root:  sudo bash scripts/syna-cli.sh [--trace] [--timeout <ms>]
# Launches synaTudor's CLI with the HP "110" driver against 06cb:00f0 / 06cb:00e9.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CLI="$SCRIPT_DIR/../work/synaTudor/build/cli/tudor_cli"
TARGET_HOME="$HOME"
if [ -n "${SUDO_USER:-}" ]; then
  TARGET_HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6 || echo "$HOME")"
fi
STORE="${TUDOR_STORE:-$TARGET_HOME/.tudor-store}"
LOG=/tmp/syna-cli.log

TRACE_FLAG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --trace)
      TRACE_FLAG="-t"
      shift
      ;;
    --timeout)
      export SYNA_USB_TIMEOUT="${2:?missing ms}"
      shift 2
      ;;
    *)
      shift
      ;;
  esac
done

# Auto-detect supported HP 110 sensor PID unless PID env var is provided
DETECTED_PID="${PID:-}"
for d in /sys/bus/usb/devices/*; do
  if [ -f "$d/idVendor" ] && [ "$(cat "$d/idVendor")" = "06cb" ]; then
    dev_pid="$(cat "$d/idProduct" 2>/dev/null || true)"
    if [ "$dev_pid" = "00f0" ] || [ "$dev_pid" = "00e9" ]; then
      echo on > "$d/power/control" 2>/dev/null || true
      if [ -z "$DETECTED_PID" ]; then
        DETECTED_PID="$dev_pid"
      fi
    fi
  fi
done
DETECTED_PID="${DETECTED_PID:-00f0}"
systemctl stop fprintd 2>/dev/null || true

echo "############################################################"
echo "# tudor_cli + HP 110 driver, sensor 06cb:$DETECTED_PID"
echo "# At the menu:  e=enroll  i=identify  q=query  w=wipe  s=shutdown"
echo "# Full output is also saved to $LOG"
echo "############################################################"
echo
stdbuf -o0 -e0 "$CLI" "$STORE" -v $TRACE_FLAG -P"$DETECTED_PID" 2>&1 | tee "$LOG"
ec=${PIPESTATUS[0]}
sig=$((ec - 128))
echo "### tudor_cli exit code: $ec  (if >128: killed by signal $sig; 11=SEGV, 6=ABRT) ###" | tee -a "$LOG"
