# Maintainer: rudraksha007
pkgname=rushell
pkgver=0.1.0
pkgrel=1
pkgdesc="Fluid Wayland desktop shell built with Quickshell for Hyprland"
arch=('any')
url="https://github.com/rudraksha007/Rushell"
license=('LicenseRef-custom')
depends=(
    'quickshell'
    'hyprland'
    'python'
    'bash'
    'pipewire-pulse'
    'wireplumber'
    'inotify-tools'
    'procps-ng'
    'psmisc'
    'pciutils'
    'curl'
    'ttf-font-nerd'
)
optdepends=(
    'rushell-files: Maia file manager, Quick Share daemon, and Google Drive integration'
    'rushell-miner: Bitcoin lottery slot machine widget and Stratum V1 daemon'
    'rushell-watcher: screen time tracker daemon and analytics dashboard'
    'rushell-tasks: Google Tasks and Calendar integration module'
    'awww: animated wallpaper daemon and transitions'
    'gpu-screen-recorder: screen recording action in Action Center'
    'hyprshot: region screenshot capture in Action Center'
    'python-requests: Google Tasks and Calendar integration'
    'libnotify: desktop reminder notifications for Google Tasks'
    'xdg-utils: browser OAuth login flow for Google Tasks'
    'networkmanager: Wi-Fi management panel'
    'bluez: Bluetooth management panel'
    'upower: battery and power profile telemetry'
    'polkit: privilege elevation for hardware toggles'
    'noto-fonts: recommended UI typography fallback'
)
backup=('etc/xdg/autostart/rushell-supervisor.desktop')
install=rushell.install
source=()

package() {
    local share_dir="$pkgdir/usr/share/rushell/main"
    local doc_dir="$pkgdir/usr/share/doc/rushell"

    install -dm755 "$share_dir" "$doc_dir" "$pkgdir/usr/bin"

    # Entry point
    install -Dm644 "$startdir/shell.qml" "$share_dir/shell.qml"

    # First-party QML modules, qmldir files, Python daemons/services, and module resources
    while IFS= read -r -d '' file; do
        local rel="${file#$startdir/}"
        local mode=644
        if [[ "$file" == *.py || -x "$file" ]]; then
            mode=755
        fi
        install -Dm"$mode" "$file" "$share_dir/$rel"
    done < <(
        find "$startdir/modules" -type f \
            ! -path '*/modules/miner/*' \
            ! -path '*/modules/screentime/*' \
            ! -path '*/modules/tasks/*' \
            ! -path '*/modules/files/*' \
            ! -path '*/modules/quickshare/daemon/*' \
            ! -path '*/.github/*' \
            ! -path '*/__pycache__/*' \
            ! -name '.git' \
            ! -name '.gitignore' \
            ! -name 'README.md' \
            ! -name '*.pyc' \
            ! -name 'test_*.py' \
            ! -name 'temp_*' \
            -print0
    )

    # Themes
    while IFS= read -r -d '' file; do
        local rel="${file#$startdir/}"
        install -Dm644 "$file" "$share_dir/$rel"
    done < <(find "$startdir/themes" -type f -print0)

    # Assets (if present)
    if [[ -d "$startdir/assets" ]]; then
        while IFS= read -r -d '' file; do
            local rel="${file#$startdir/}"
            install -Dm644 "$file" "$share_dir/$rel"
        done < <(find "$startdir/assets" -type f -print0)
    fi

    # Default Hyprland configuration templates
    while IFS= read -r -d '' file; do
        local rel="${file#$startdir/}"
        install -Dm644 "$file" "$share_dir/$rel"
    done < <(find "$startdir/hypr" -type f -print0)

    # Launcher, session supervisor, and opt-in Hyprland setup script
    install -Dm755 "$startdir/scripts/rushell" "$pkgdir/usr/bin/rushell"
    install -Dm755 "$startdir/scripts/rushell-supervisor" "$share_dir/scripts/rushell-supervisor"
    ln -s "/usr/share/rushell/main/scripts/rushell-supervisor" "$pkgdir/usr/bin/rushell-supervisor"
    install -Dm755 "$startdir/scripts/rushell-hypr-setup.sh" "$share_dir/scripts/rushell-hypr-setup.sh"
    ln -s "/usr/share/rushell/main/scripts/rushell-hypr-setup.sh" "$pkgdir/usr/bin/rushell-hypr-setup"

    # Desktop entries & XDG autostart
    install -Dm644 "$startdir/packaging/rushell-settings.desktop" "$pkgdir/usr/share/applications/rushell-settings.desktop"
    install -Dm644 "$startdir/packaging/rushell-supervisor.desktop" "$pkgdir/etc/xdg/autostart/rushell-supervisor.desktop"

    # Documentation
    install -Dm644 "$startdir/README.md" "$doc_dir/README.md"
    if [[ -f "$startdir/docs/PACKAGING.md" ]]; then
        install -Dm644 "$startdir/docs/PACKAGING.md" "$doc_dir/PACKAGING.md"
    fi
    if [[ -f "$startdir/docs/ARCH_REPO.md" ]]; then
        install -Dm644 "$startdir/docs/ARCH_REPO.md" "$doc_dir/ARCH_REPO.md"
    fi
    if [[ -f "$startdir/docs/FILES.md" ]]; then
        install -Dm644 "$startdir/docs/FILES.md" "$doc_dir/FILES.md"
    fi
}
