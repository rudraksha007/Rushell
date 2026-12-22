# Rushell Dedicated Pacman Repository Setup & Operations

This guide documents how to set up, sign, host, and maintain the dedicated **Rushell** Arch Linux pacman repository inside `rudraksha007/Rushell` (using a dedicated `gh-pages` branch served at `https://rudraksha007.github.io/Rushell/`), as well as how end users install, upgrade, and remove Rushell packages.

> **Branch & Repository Isolation**
> - No extra GitHub repository is created; everything stays inside `rudraksha007/Rushell`.
> - All source code, PKGBUILDs, and workflows remain on `master`.
> - The `gh-pages` branch holds **only** the built pacman repository (`index.html`, `repo/rushell.gpg`, `repo/x86_64/`). Publishing never modifies or overwrites `master`.
> - Project Pages under `https://rudraksha007.github.io/Rushell/` are completely separate from the `rudraksha007.github.io` portfolio repository and do not interfere with it.

## Packages Published

| Package | Architecture | Source Repository | Installed Paths |
| :--- | :--- | :--- | :--- |
| `rushell` | `any` | `rudraksha007/Rushell` | `/usr/bin/rushell`, `/usr/bin/rushell-supervisor`, `/usr/bin/rushell-hypr-setup`, `/usr/share/rushell/main/`, `/etc/xdg/autostart/rushell-supervisor.desktop`, `/usr/share/applications/rushell-settings.desktop` |
| `rushell-files` | `x86_64` | `rudraksha007/Rushell-files` + `rudraksha007/Rushell-quickshare` (`daemon/`) | `/usr/bin/maia`, `/usr/bin/rushell-quickshare`, `/usr/share/rushell/files/`, desktop entry, metainfo, icon |
| `rushell-miner` | `any` | `rudraksha007/Rushell-miner` | `/usr/share/rushell/miner/`, `/usr/share/doc/rushell-miner/` |
| `rushell-watcher` | `any` | `rudraksha007/Rushell-watcher` | `/usr/share/rushell/watcher/`, `/usr/share/doc/rushell-watcher/` |
| `rushell-tasks` | `any` | `rudraksha007/Rushell-tasks` | `/usr/share/rushell/tasks/`, `/usr/share/doc/rushell-tasks/` |

## End-User Setup

### 1. Import & Trust the Repository GPG Key

```bash
curl -fsSL https://rudraksha007.github.io/Rushell/repo/rushell.gpg | sudo pacman-key --add -
sudo pacman-key --lsign-key <GPG_KEY_FINGERPRINT>
```

> The exact key fingerprint is displayed on the GitHub Pages landing page at `https://rudraksha007.github.io/Rushell/`.

### 2. Add `[rushell]` to `/etc/pacman.conf`

```ini
[rushell]
SigLevel = Required DatabaseOptional
Server = https://rudraksha007.github.io/Rushell/repo/$arch
```

### 3. Install, Upgrade, or Remove

```bash
# Install core shell
sudo pacman -Sy rushell

# Install optional modules
sudo pacman -S rushell-files rushell-miner rushell-watcher rushell-tasks

# Upgrade all packages (including Rushell)
sudo pacman -Syu

# Remove individual modules or the core shell (user configs are preserved)
sudo pacman -R rushell-miner
sudo pacman -R rushell
```

## Maintainer Setup (One-Time Manual Configuration)

### 1. Generate a Dedicated Repository Signing Key

Do **not** commit the private key to Git. Generate a dedicated GPG key for signing pacman packages and databases:

```bash
gpg --full-generate-key
# Recommended: RSA (sign only), 4096 bits, non-expiring or 2-year rotation
```

Find the key fingerprint:

```bash
gpg --list-secret-keys --keyid-format=long
```

Export the private key (for GitHub Actions secret) and public key (for verification/backup):

```bash
gpg --armor --export-secret-keys <KEY_FINGERPRINT> > rushell-private.asc
gpg --armor --export <KEY_FINGERPRINT> > rushell.gpg
```

Store `rushell-private.asc` in a password manager and delete the local plain-text file once uploaded to GitHub Secrets.

### 2. Configure GitHub Secrets

In **`rudraksha007/Rushell` → Settings → Secrets and variables → Actions**:

| Secret | Required | Description |
| :--- | :--- | :--- |
| `GPG_PRIVATE_KEY` | Yes (for signed repo) | ASCII-armored private GPG key (`rushell-private.asc`). If omitted, CI warns and publishes an unsigned database. |
| `GPG_PASSPHRASE` | If key has passphrase | Passphrase for `GPG_PRIVATE_KEY`. |
| `GPG_KEY_ID` | Optional | Fingerprint/ID to sign with (defaults to the first secret key in `GPG_PRIVATE_KEY`). |

In each **independent module repository** (`Rushell-files`, `Rushell-quickshare`, `Rushell-miner`, `Rushell-watcher`, `Rushell-tasks`):

| Secret | Required | Description |
| :--- | :--- | :--- |
| `RUSHELL_REPO_DISPATCH_TOKEN` | Optional | Fine-grained GitHub PAT with `Contents: Read and write` (for `repository_dispatch`) on `rudraksha007/Rushell`. When set, publishing a release in that module repo automatically triggers the central pacman repo rebuild. |

### 3. Enable GitHub Pages

1. Run `.github/workflows/build-packages.yml` once manually (**Actions → Build & Publish Arch Packages → Run workflow** with `publish_repo: true`) to create the `gh-pages` branch.
2. Go to **Settings → Pages → Build and deployment**.
3. Set **Source** to **Deploy from a branch**, select **`gh-pages`**, folder **`/ (root)`**, and click **Save**.
4. Verify the landing page at `https://rudraksha007.github.io/Rushell/` and the database at `https://rudraksha007.github.io/Rushell/repo/x86_64/rushell.db`.

## How Automated Publishing Works

`.github/workflows/build-packages.yml` triggers on:
- `release: [published]`
- `push: tags: ['v*']`
- `repository_dispatch: [module-release]` (from independent module repos)
- `workflow_dispatch` (manual build/publish with package selection)

Each release:
1. Builds requested `.pkg.tar.zst` packages inside `archlinux:base-devel` containers and validates them with `scripts/rushell-repo.sh verify`.
2. Checks out the existing `gh-pages` branch so packages from other modules are preserved across independent releases.
3. Replaces only the superseded archive(s) for the newly built package(s).
4. Signs packages and databases with `GPG_PRIVATE_KEY` (inside a temporary `GNUPGHOME` wiped in `if: always()`).
5. Copies `rushell.db.tar.gz` → `rushell.db` and `rushell.files.tar.gz` → `rushell.files` (and `.sig` files) so GitHub Pages serves them reliably without symlink issues.
6. Exports `repo/rushell.gpg`, updates `index.html`, and commits to `gh-pages`.

## Local Building & Repository Testing

Use `scripts/rushell-repo.sh` to build, verify, and generate a local pacman repository:

```bash
# Build all 5 packages into build/arch-repo/x86_64/
./scripts/rushell-repo.sh build all

# Build specific package(s)
./scripts/rushell-repo.sh build rushell rushell-miner

# Verify built archives
./scripts/rushell-repo.sh verify build/arch-repo/x86_64/*.pkg.tar.zst

# Generate (and optionally sign) the local repository database
./scripts/rushell-repo.sh update-db --repo-dir build/arch-repo/x86_64
# With GPG signing:
./scripts/rushell-repo.sh update-db --repo-dir build/arch-repo/x86_64 --sign --key <KEY_FINGERPRINT> --export-key
```
