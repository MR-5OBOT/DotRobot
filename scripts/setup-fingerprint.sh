#!/usr/bin/env bash
# setup-fingerprint.sh - fingerprint auth from zero on Arch + Hyprland.
#
# Installs fprintd/libfprint, detects a supported reader, enrolls a finger,
# and optionally wires up sudo.
#
# hyprlock needs no PAM changes - it talks to fprintd over D-Bus. The
# relevant config already lives in dotfiles/.config/hypr/hyprlock.conf
# (auth.fingerprint block); this script only verifies it is present.

set -uo pipefail

# pacman_install and log/warn/die; lib.sh turns on set -e, but this script checks each step itself.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
set +e

PAM_SUDO=/etc/pam.d/sudo
HYPRLOCK_CONF="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprlock.conf"
FINGER=right-index-finger

command -v pacman >/dev/null || die "this script targets Arch (pacman not found)"
[[ $EUID -eq 0 ]] && die "run as your normal user, not root - enrollment is per-user"

# ---------------------------------------------------------------- 1. install
log "Installing fprintd + libfprint"
pacman_install fprintd libfprint || die "install failed"
log "installed"

# ---------------------------------------------------------- 2. detect reader
log "Looking for a fingerprint reader with fprintd"
DEVSTATUS=0
DEVLIST=$(LC_ALL=C fprintd-list "$USER" 2>&1) || DEVSTATUS=$?
if grep -qiE 'NoSuchDevice|No devices available|found 0 devices' <<<"$DEVLIST"; then
    warn "No supported fingerprint reader found; skipping enrollment."
    warn "Check https://fprint.freedesktop.org/supported-devices.html for device support."
    exit 0
elif [[ $DEVSTATUS -ne 0 ]] || ! grep -qE "found [1-9][0-9]* device" <<<"$DEVLIST"; then
    warn "$DEVLIST"
    die "Could not check fingerprint readers with fprintd."
fi
DEVNAME=$(sed -n 's/.* \(for\|on\) \(.*\)\.$/\2/p' <<<"$DEVLIST" | head -1)
log "Fingerprint reader found${DEVNAME:+: $DEVNAME}"

# ---------------------------------------------------------------- 4. enroll
log "Checking enrollment for $USER"
if grep -q "^Fingerprints for" <<<"$DEVLIST"; then
    log "already enrolled:"
    grep '^ - #' <<<"$DEVLIST" || true
else
    log "Enrolling $FINGER - lift and re-place your finger repeatedly"
    log "Center the pad of the finger; a Match-on-Chip sensor may want 15-20 scans"
    fprintd-enroll -f "$FINGER" || die "enrollment failed"
    log "enrolled $FINGER"
fi

# ---------------------------------------------------------------- 5. verify
log "Verifying the sensor"
if fprintd-verify 2>&1 | grep -q "verify-match"; then
    log "verify-match"
else
    warn "verification did not match - re-run and try a cleaner scan"
fi

# -------------------------------------------------------------- 6. hyprlock
log "Checking hyprlock config"
if [[ -f "$HYPRLOCK_CONF" ]] && grep -q "fingerprint" "$HYPRLOCK_CONF"; then
    log "auth.fingerprint block present in $HYPRLOCK_CONF"
else
    warn "no fingerprint block in $HYPRLOCK_CONF - add:"
    cat <<'EOF'

    auth {
        fingerprint {
            enabled = true
            ready_message = (or scan)
            present_message = (scanning)
        }
    }
EOF
fi

# ------------------------------------------------------------------ 7. sudo
read -rp "Use fingerprint for sudo too? [y/N] " reply
[[ "$reply" =~ ^[Yy] ]] && WANT_SUDO=yes || WANT_SUDO=no

if [[ "$WANT_SUDO" == yes ]]; then
    log "Adding pam_fprintd to $PAM_SUDO"
    if grep -q "pam_fprintd.so" "$PAM_SUDO"; then
        log "already configured"
    elif [[ ! -f /usr/lib/security/pam_fprintd.so ]]; then
        warn "pam_fprintd.so missing - skipping sudo"
    else
        sudo cp --update=none "$PAM_SUDO" "$PAM_SUDO.bak" || die "could not back up $PAM_SUDO"
        # 'sufficient' means a failed scan falls through to the password
        # prompt, so a broken sensor can never lock you out of sudo.
        sudo sed -i '1a auth       sufficient  pam_fprintd.so' "$PAM_SUDO" \
            || die "could not edit $PAM_SUDO"
        log "added (backup at $PAM_SUDO.bak, revert with: sudo cp $PAM_SUDO.bak $PAM_SUDO)"
    fi
fi

printf '\nDone. Test with:\n'
printf '  fprintd-verify        # sensor\n'
printf '  hyprlock --grace 5    # lock screen\n'
[[ "$WANT_SUDO" == yes ]] && printf '  sudo -k && sudo true  # sudo\n'
exit 0
