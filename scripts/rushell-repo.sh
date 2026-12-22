#!/usr/bin/env bash
# Rushell Arch Linux package builder and pacman repository generator.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." >/dev/null 2>&1 && pwd)"

REPO_NAME="rushell"
DEFAULT_ARCH="x86_64"
DEFAULT_OUT="${REPO_ROOT}/build/arch-repo/${DEFAULT_ARCH}"
ALL_PACKAGES=(rushell rushell-files rushell-miner rushell-watcher rushell-tasks)

usage() {
    cat <<'EOF'
Usage: rushell-repo.sh <command> [options]

Commands:
  build [OPTIONS] [PKG...]
      Build one or more Rushell pacman packages (.pkg.tar.zst).
      Defaults to building all packages:
        rushell rushell-files rushell-miner rushell-watcher rushell-tasks

      Options:
        --out DIR       Output directory for .pkg.tar.zst (default: build/arch-repo/x86_64)
        --nodeps        Pass --nodeps to makepkg (useful in minimal CI containers)
        --syncdeps      Pass --syncdeps to makepkg

  update-db [OPTIONS]
      Generate (and optionally GPG-sign) the pacman repository database in --repo-dir.

      Options:
        --repo-dir DIR  Directory containing .pkg.tar.zst files (default: build/arch-repo/x86_64)
        --sign          Sign packages and repository database with GPG
        --key KEYID     GPG key ID or fingerprint to sign with
        --gpg-home DIR  Custom GNUPGHOME directory
        --export-key    Export armored public key to <repo-dir>/../rushell.gpg

  verify [PKG...]
      Inspect built .pkg.tar.zst archives for expected files and metadata.
EOF
}

pkg_dir_for() {
    case "$1" in
        rushell)         printf '%s\n' "${REPO_ROOT}" ;;
        rushell-files)   printf '%s\n' "${REPO_ROOT}/packaging/arch/rushell-files" ;;
        rushell-miner)   printf '%s\n' "${REPO_ROOT}/modules/miner" ;;
        rushell-watcher) printf '%s\n' "${REPO_ROOT}/modules/screentime" ;;
        rushell-tasks)   printf '%s\n' "${REPO_ROOT}/modules/tasks" ;;
        *)
            echo "Error: Unknown package '$1'" >&2
            return 1
            ;;
    esac
}

cmd_build() {
    local out_dir="$DEFAULT_OUT"
    local makepkg_flags=(-f --noconfirm)
    local targets=()

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --out)      out_dir="$2"; shift 2 ;;
            --nodeps)   makepkg_flags+=(--nodeps); shift ;;
            --syncdeps) makepkg_flags+=(--syncdeps); shift ;;
            -h|--help)  usage; exit 0 ;;
            *)          targets+=("$1"); shift ;;
        esac
    done

    if [[ ${#targets[@]} -eq 0 || "${targets[0]}" == "all" ]]; then
        targets=("${ALL_PACKAGES[@]}")
    fi

    mkdir -p "$out_dir"
    out_dir="$(readlink -f "$out_dir")"

    for pkg in "${targets[@]}"; do
        local pdir
        pdir="$(pkg_dir_for "$pkg")"
        if [[ ! -f "$pdir/PKGBUILD" ]]; then
            echo "Error: PKGBUILD not found for '$pkg' at $pdir/PKGBUILD" >&2
            exit 1
        fi
        echo "==> Building package: $pkg ($pdir)"
        (
            cd "$pdir"
            export PKGDEST="$out_dir"
            export RUSHELL_REPO_ROOT="$REPO_ROOT"
            makepkg "${makepkg_flags[@]}"
        )
    done

    echo "==> Built packages in $out_dir:"
    ls -lh "$out_dir"/*.pkg.tar.zst 2>/dev/null || true
}

gpg_sign_file() {
    local file="$1"
    local key_id="${2:-}"
    local gpg_home="${3:-}"
    local args=(--batch --yes --detach-sign --no-armor)
    if [[ -n "$gpg_home" ]]; then
        args+=(--homedir "$gpg_home")
    fi
    if [[ -n "$key_id" ]]; then
        args+=(--local-user "$key_id")
    fi
    if [[ -n "${GPG_PASSPHRASE:-}" ]]; then
        args+=(--pinentry-mode loopback --passphrase-fd 0)
        printf '%s' "$GPG_PASSPHRASE" | gpg "${args[@]}" -o "${file}.sig" "$file"
    else
        gpg "${args[@]}" -o "${file}.sig" "$file"
    fi
}

cmd_update_db() {
    local repo_dir="$DEFAULT_OUT"
    local do_sign=false
    local key_id=""
    local gpg_home=""
    local export_key=false

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --repo-dir)   repo_dir="$2"; shift 2 ;;
            --sign)       do_sign=true; shift ;;
            --key)        key_id="$2"; shift 2 ;;
            --gpg-home)   gpg_home="$2"; shift 2 ;;
            --export-key) export_key=true; shift ;;
            -h|--help)    usage; exit 0 ;;
            *)            echo "Error: Unknown option '$1'" >&2; exit 1 ;;
        esac
    done

    repo_dir="$(readlink -f "$repo_dir")"
    if [[ ! -d "$repo_dir" ]]; then
        echo "Error: Repository directory does not exist: $repo_dir" >&2
        exit 1
    fi

    shopt -s nullglob
    local pkgs=("$repo_dir"/*.pkg.tar.zst)
    shopt -u nullglob
    if [[ ${#pkgs[@]} -eq 0 ]]; then
        echo "Error: No .pkg.tar.zst files found in $repo_dir" >&2
        exit 1
    fi

    if [[ "$do_sign" == true ]]; then
        for pkg in "${pkgs[@]}"; do
            if [[ ! -f "${pkg}.sig" ]]; then
                echo "==> Signing $(basename "$pkg")"
                gpg_sign_file "$pkg" "$key_id" "$gpg_home"
            fi
        done
    fi

    echo "==> Generating pacman database ${REPO_NAME}.db.tar.gz in $repo_dir"
    rm -f "$repo_dir/${REPO_NAME}.db" "$repo_dir/${REPO_NAME}.db.sig" \
          "$repo_dir/${REPO_NAME}.db.tar.gz" "$repo_dir/${REPO_NAME}.db.tar.gz.sig" \
          "$repo_dir/${REPO_NAME}.files" "$repo_dir/${REPO_NAME}.files.sig" \
          "$repo_dir/${REPO_NAME}.files.tar.gz" "$repo_dir/${REPO_NAME}.files.tar.gz.sig"

    (
        cd "$repo_dir"
        if [[ -n "$gpg_home" ]]; then
            export GNUPGHOME="$gpg_home"
        fi
        # Add packages without symlinks issue (we copy .tar.gz -> .db/.files afterwards)
        repo-add --remove "${REPO_NAME}.db.tar.gz" ./*.pkg.tar.zst
    )

    if [[ "$do_sign" == true ]]; then
        echo "==> Signing repository databases"
        gpg_sign_file "$repo_dir/${REPO_NAME}.db.tar.gz" "$key_id" "$gpg_home"
        gpg_sign_file "$repo_dir/${REPO_NAME}.files.tar.gz" "$key_id" "$gpg_home"
    fi

    # Replace symlinks with regular files so static hosts (GitHub Pages) serve them reliably
    rm -f "$repo_dir/${REPO_NAME}.db" "$repo_dir/${REPO_NAME}.files"
    cp -f "$repo_dir/${REPO_NAME}.db.tar.gz" "$repo_dir/${REPO_NAME}.db"
    cp -f "$repo_dir/${REPO_NAME}.files.tar.gz" "$repo_dir/${REPO_NAME}.files"
    if [[ -f "$repo_dir/${REPO_NAME}.db.tar.gz.sig" ]]; then
        cp -f "$repo_dir/${REPO_NAME}.db.tar.gz.sig" "$repo_dir/${REPO_NAME}.db.sig"
    fi
    if [[ -f "$repo_dir/${REPO_NAME}.files.tar.gz.sig" ]]; then
        cp -f "$repo_dir/${REPO_NAME}.files.tar.gz.sig" "$repo_dir/${REPO_NAME}.files.sig"
    fi

    if [[ "$export_key" == true ]]; then
        local out_key
        out_key="$(dirname "$repo_dir")/rushell.gpg"
        local gargs=(--armor --export)
        if [[ -n "$gpg_home" ]]; then
            gargs+=(--homedir "$gpg_home")
        fi
        if [[ -n "$key_id" ]]; then
            gargs+=("$key_id")
        fi
        gpg "${gargs[@]}" > "$out_key"
        echo "==> Exported public key to $out_key"
    fi

    echo "==> Repository updated successfully at $repo_dir"
    ls -lh "$repo_dir"
}

cmd_verify() {
    if [[ $# -eq 0 ]]; then
        echo "Usage: rushell-repo.sh verify <pkg.pkg.tar.zst ...>" >&2
        exit 1
    fi

    for pkg in "$@"; do
        echo "==> Verifying $pkg"
        local contents
        contents="$(tar -tf "$pkg")"
        grep -qx '.PKGINFO' <<<"$contents" || { echo "Missing .PKGINFO in $pkg" >&2; exit 1; }
        local base
        base="$(basename "$pkg")"
        case "$base" in
            rushell-files-*)
                grep -qx 'usr/bin/maia' <<<"$contents"
                grep -qx 'usr/share/rushell/files/manifest.json' <<<"$contents"
                grep -qx 'usr/share/rushell/files/FilesSettingsPage.qml' <<<"$contents"
                grep -qx 'usr/share/rushell/files/google_drive.py' <<<"$contents"
                ;;
            rushell-miner-*)
                grep -qx 'usr/share/rushell/miner/manifest.json' <<<"$contents"
                grep -qx 'usr/share/rushell/miner/mining_daemon.py' <<<"$contents"
                ;;
            rushell-watcher-*)
                grep -qx 'usr/share/rushell/watcher/manifest.json' <<<"$contents"
                grep -qx 'usr/share/rushell/watcher/screentime_daemon.py' <<<"$contents"
                ;;
            rushell-tasks-*)
                grep -qx 'usr/share/rushell/tasks/manifest.json' <<<"$contents"
                grep -qx 'usr/share/rushell/tasks/google_tasks.py' <<<"$contents"
                ;;
            rushell-*)
                grep -qx 'usr/bin/rushell' <<<"$contents"
                grep -qx 'usr/bin/rushell-supervisor' <<<"$contents"
                grep -qx 'usr/bin/rushell-hypr-setup' <<<"$contents"
                grep -qx 'usr/share/rushell/main/shell.qml' <<<"$contents"
                if grep -q '^usr/share/rushell/main/modules/files/' <<<"$contents"; then
                    echo "Error: rushell core package must not bundle modules/files/" >&2
                    exit 1
                fi
                if grep -q '^usr/share/rushell/main/modules/quickshare/daemon/' <<<"$contents"; then
                    echo "Error: rushell core package must not bundle quickshare/daemon/" >&2
                    exit 1
                fi
                ;;
        esac
        echo "    OK: $base"
    done
}

main() {
    local cmd="${1:-}"
    if [[ -z "$cmd" || "$cmd" == "-h" || "$cmd" == "--help" ]]; then
        usage
        exit 0
    fi
    shift
    case "$cmd" in
        build)     cmd_build "$@" ;;
        update-db) cmd_update_db "$@" ;;
        verify)    cmd_verify "$@" ;;
        *)         echo "Error: Unknown command '$cmd'" >&2; usage; exit 1 ;;
    esac
}

main "$@"
