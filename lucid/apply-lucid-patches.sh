#!/usr/bin/env bash
# Re-apply personal Lucid QML patches to ~/.config/quickshell after a Lucid update.
# Usage:
#   ./apply-lucid-patches.sh            # apply all patches (idempotent)
#   ./apply-lucid-patches.sh --check    # dry-run status only
#   ./apply-lucid-patches.sh --restart  # apply and restart Quickshell

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
PATCH_DIR="$SCRIPT_DIR/patches"
HYPR_PATCH_DIR="$REPO_DIR/hypr/patches"
TARGET_DIR="${LUCID_QUICKSHELL_DIR:-$HOME/.config/quickshell}"
HYPR_TARGET_DIR="${LUCID_HYPR_DIR:-$HOME/.config/hypr}"

CHECK_ONLY=0
DO_RESTART=0

for arg in "$@"; do
    case "$arg" in
        --check) CHECK_ONLY=1 ;;
        --restart) DO_RESTART=1 ;;
        -h|--help)
            sed -n '2,6p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 2
            ;;
    esac
done

if [[ ! -d "$TARGET_DIR" ]]; then
    echo "Target directory not found: $TARGET_DIR" >&2
    exit 1
fi

if ! command -v patch >/dev/null 2>&1; then
    echo "Missing required command: patch (install with: sudo pacman -S patch)" >&2
    exit 1
fi

shopt -s nullglob

applied=0
skipped=0
failed=0

apply_patch_dir() {
    local patch_dir="$1"
    local target_dir="$2"
    local label="$3"

    [[ -d "$patch_dir" && -d "$target_dir" ]] || return 0
    local patches=("$patch_dir"/*.patch)
    (( ${#patches[@]} > 0 )) || return 0

    for patch_file in "${patches[@]}"; do
        local name
        name="$(basename "$patch_file")"
        if patch -p1 -R --dry-run --silent -f -d "$target_dir" < "$patch_file" >/dev/null 2>&1; then
            echo "[SKIP] ($label) $name (already applied)"
            skipped=$((skipped + 1))
        elif patch -p1 --dry-run --silent -f -d "$target_dir" < "$patch_file" >/dev/null 2>&1; then
            if (( CHECK_ONLY )); then
                echo "[READY] ($label) $name (can apply cleanly)"
            else
                patch -p1 --no-backup-if-mismatch -f -d "$target_dir" < "$patch_file" >/dev/null
                echo "[OK] ($label) $name (applied)"
                applied=$((applied + 1))
            fi
        else
            echo "[FAIL] ($label) $name (conflict — upstream Lucid likely changed this file)" >&2
            failed=$((failed + 1))
        fi
    done
}

apply_patch_dir "$PATCH_DIR" "$TARGET_DIR" "quickshell"
apply_patch_dir "$HYPR_PATCH_DIR" "$HYPR_TARGET_DIR" "hypr"

echo ""
echo "Summary: applied=$applied skipped=$skipped failed=$failed"

if (( failed > 0 )); then
    exit 1
fi

if (( DO_RESTART && ! CHECK_ONLY )); then
    echo "Restarting Quickshell..."
    pkill -x quickshell || true
    for _ in $(seq 1 20); do
        pgrep -x quickshell >/dev/null || break
        sleep 0.1
    done
    nohup setsid "$HOME/.config/lucid/launch-shell.sh" >/dev/null 2>&1 < /dev/null &
    echo "Quickshell restarted."
fi
