#!/usr/bin/env bash
# Opt-in Hyprland Lua setup helper for Rushell.
# Supports:
#   1. Fresh Hyprland Lua configuration installation (--fresh)
#   2. Integration with an existing ~/.config/hypr/hyprland.lua (--integrate)
#   3. Manual configuration instructions (--manual)
#
# Never overwrites existing user configuration without explicit consent,
# and always preserves timestamped backups before modifying existing files.

set -euo pipefail

SHARE_DIR="${RUSHELL_SHARE_DIR:-/usr/share/rushell/main}"
HYPR_SRC="${SHARE_DIR}/hypr"

if [[ ! -d "$HYPR_SRC" ]]; then
    SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
    REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." &>/dev/null && pwd)"
    if [[ -d "$REPO_ROOT/hypr" ]]; then
        SHARE_DIR="$REPO_ROOT"
        HYPR_SRC="$SHARE_DIR/hypr"
    fi
fi

HYPR_DEST="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
RUSHELL_CFG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/rushell"
RUSHELL_DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/rushell"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"

ASSUME_YES=false
MODE=""

print_usage() {
    cat <<'EOF'
Usage: rushell setup-hypr [MODE] [OPTIONS]

Opt-in Hyprland configuration modes:
  --fresh       Install default hyprland.lua + rushell.lua into ~/.config/hypr/
  --integrate   Install rushell.lua and add require("rushell") to existing hyprland.lua
  --manual      Print manual integration instructions without modifying any files
  --yes         Explicitly confirm modifying/backing up existing files (for scripted use)
  -h, --help    Show this help message

If no mode is given, an interactive menu is displayed.
Existing files are never overwritten without explicit consent, and timestamped
backups (*.bak.YYYYMMDD_HHMMSS) are always preserved before changes.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --fresh)
            MODE="fresh"
            shift
            ;;
        --integrate)
            MODE="integrate"
            shift
            ;;
        --manual)
            MODE="manual"
            shift
            ;;
        --yes|-y)
            ASSUME_YES=true
            shift
            ;;
        -h|--help)
            print_usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            print_usage >&2
            exit 1
            ;;
    esac
done

confirm_action() {
    local prompt="$1"
    if [[ "$ASSUME_YES" == true ]]; then
        return 0
    fi
    if [[ ! -t 0 ]]; then
        echo "Refusing to modify existing files without interactive confirmation or --yes." >&2
        return 1
    fi
    local reply=""
    if ! read -r -p "$prompt [y/N]: " reply; then
        echo ""
        return 1
    fi
    [[ "$reply" =~ ^[Yy]([Ee][Ss])?$ ]]
}

backup_file() {
    local target="$1"
    if [[ -e "$target" || -L "$target" ]]; then
        local backup="${target}.bak.${TIMESTAMP}"
        cp -a "$target" "$backup"
        echo "  Backup preserved: $backup"
    fi
}

install_file_safely() {
    local src="$1"
    local dest="$2"

    if [[ ! -f "$src" ]]; then
        echo "Error: Packaged template missing: $src" >&2
        return 1
    fi

    if [[ -e "$dest" || -L "$dest" ]]; then
        if cmp -s "$src" "$dest"; then
            echo "  Up to date (unchanged): $dest"
            return 0
        fi
        if ! confirm_action "Existing file '$dest' differs. Back up and replace it?"; then
            echo "  Skipped modifying: $dest"
            return 1
        fi
        backup_file "$dest"
    fi

    mkdir -p "$(dirname -- "$dest")"
    install -Dm644 "$src" "$dest"
    echo "  Installed: $dest"
}

ensure_user_dirs() {
    mkdir -p \
        "$RUSHELL_CFG_DIR" \
        "$RUSHELL_DATA_DIR" \
        "${XDG_STATE_HOME:-$HOME/.local/state}/rushell" \
        "${XDG_CACHE_HOME:-$HOME/.cache}/rushell" \
        "$HOME/Pictures/Wallpapers" \
        "$HOME/Pictures/Screenshots" \
        "$HOME/Videos/Recordings"
}

run_fresh_install() {
    echo "=== Rushell Fresh Hyprland Lua Configuration ==="
    echo "Target directory: $HYPR_DEST"

    local existing=()
    [[ -e "$HYPR_DEST/hyprland.lua" || -L "$HYPR_DEST/hyprland.lua" ]] && existing+=("$HYPR_DEST/hyprland.lua")
    [[ -e "$HYPR_DEST/rushell.lua" || -L "$HYPR_DEST/rushell.lua" ]] && existing+=("$HYPR_DEST/rushell.lua")

    if [[ ${#existing[@]} -gt 0 ]]; then
        echo "Existing Hyprland files detected:"
        for f in "${existing[@]}"; do
            echo "  - $f"
        done
        if ! confirm_action "Create timestamped backups of these files and install fresh Rushell Hyprland configs?"; then
            echo "Aborted. Existing configuration was not modified."
            exit 1
        fi
    fi

    mkdir -p "$HYPR_DEST"

    if [[ -e "$HYPR_DEST/hyprland.lua" || -L "$HYPR_DEST/hyprland.lua" ]]; then
        backup_file "$HYPR_DEST/hyprland.lua"
    fi
    install -Dm644 "$HYPR_SRC/hyprland.lua" "$HYPR_DEST/hyprland.lua"
    echo "  Installed: $HYPR_DEST/hyprland.lua"

    if [[ -e "$HYPR_DEST/rushell.lua" || -L "$HYPR_DEST/rushell.lua" ]]; then
        backup_file "$HYPR_DEST/rushell.lua"
    fi
    install -Dm644 "$HYPR_SRC/rushell.lua" "$HYPR_DEST/rushell.lua"
    echo "  Installed: $HYPR_DEST/rushell.lua"

    ensure_user_dirs
    echo ""
    echo "Fresh Hyprland Lua configuration installed."
    echo "Start or reload Hyprland, or test immediately with: rushell --daemon"
}

run_integrate_existing() {
    echo "=== Integrate Rushell with Existing Hyprland Configuration ==="
    echo "Target directory: $HYPR_DEST"

    local lua_file="$HYPR_DEST/hyprland.lua"

    if [[ ! -f "$lua_file" ]]; then
        echo "No existing $lua_file found." >&2
        echo "Run 'rushell setup-hypr --fresh' for a fresh Lua installation, or '--manual' for instructions." >&2
        exit 1
    fi

    install_file_safely "$HYPR_SRC/rushell.lua" "$HYPR_DEST/rushell.lua" || true

    if grep -Eq 'require[[:space:]]*\([[:space:]]*["'\'']rushell["'\''][[:space:]]*\)' "$lua_file"; then
        echo "  Already required in $lua_file"
    else
        echo ""
        echo "Proposed addition at the top of $lua_file (so your configs below act as overrides):"
        echo '  require("rushell")'
        if confirm_action "Back up '$lua_file' and prepend require(\"rushell\")?"; then
            backup_file "$lua_file"
            local tmp_lua
            tmp_lua="$(mktemp)"
            {
                printf -- '-- Rushell defaults (anything required or configured below overrides these)\nrequire("rushell")\n\n'
                cat "$lua_file"
            } > "$tmp_lua"
            mv "$tmp_lua" "$lua_file"
            echo "  Updated: $lua_file"
        else
            echo "  Skipped editing $lua_file."
            echo '  You can add require("rushell") at the top of hyprland.lua manually later.'
        fi
    fi

    ensure_user_dirs
    echo ""
    echo "Integration complete. Reload Hyprland ('hyprctl reload') or run 'rushell --daemon'."
}

print_manual_guide() {
    cat <<EOF
=== Rushell Manual Hyprland Configuration ===

No files were modified. Reference Lua configs are installed at:
  - All-in-one Rushell module: ${HYPR_SRC}/rushell.lua
  - Full starter config:       ${HYPR_SRC}/hyprland.lua

Option A: Integrate into existing ~/.config/hypr/hyprland.lua
  cp ${HYPR_SRC}/rushell.lua ~/.config/hypr/rushell.lua
  # Add at the TOP of ~/.config/hypr/hyprland.lua (so anything below overrides Rushell):
  require("rushell")

Option B: Fresh starter ~/.config/hypr/hyprland.lua
  cp ${HYPR_SRC}/rushell.lua ~/.config/hypr/rushell.lua
  cp ${HYPR_SRC}/hyprland.lua ~/.config/hypr/hyprland.lua

User data & configuration remain separate from /usr/share/rushell/:
  - Config: ${RUSHELL_CFG_DIR}/
  - Data:   ${RUSHELL_DATA_DIR}/
EOF
}

if [[ -z "$MODE" ]]; then
    if [[ ! -t 0 ]]; then
        print_usage
        exit 1
    fi
    echo "Rushell Hyprland Setup (Opt-In)"
    echo "Packaged configs: $HYPR_SRC"
    echo "Target directory: $HYPR_DEST"
    echo ""
    echo "Choose a setup mode:"
    echo "  1) Integrate with existing ~/.config/hypr/hyprland.lua"
    echo "  2) Fresh Hyprland Lua configuration installation"
    echo "  3) Manual configuration instructions (makes no changes)"
    echo "  4) Cancel"
    echo ""
    choice=""
    if ! read -r -p "Selection [1-4]: " choice; then
        echo ""
        echo "Cancelled. No changes made."
        exit 0
    fi
    case "$choice" in
        1) MODE="integrate" ;;
        2) MODE="fresh" ;;
        3) MODE="manual" ;;
        *) echo "Cancelled. No changes made."; exit 0 ;;
    esac
fi

case "$MODE" in
    fresh) run_fresh_install ;;
    integrate) run_integrate_existing ;;
    manual) print_manual_guide ;;
esac
