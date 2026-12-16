#!/usr/bin/env bash
# Install this flake on a machine with no desktop yet. Two starting points:
#
#   the NixOS minimal ISO   partitions a disk (or uses what's mounted on
#                           /mnt), then nixos-install
#   an installed NixOS      replaces /etc/nixos, then nixos-rebuild switch
#
# Either way it picks a host (hyde, castor, or a new one it scaffolds),
# regenerates that host's hardware.nix for this machine, and sets the user's
# password. Run as root, straight from GitHub:
#
#   sudo bash <(curl -fsSL https://raw.githubusercontent.com/McKaigne/nixos/main/install.sh)
set -euo pipefail

repo=https://github.com/McKaigne/nixos
work=/tmp/nixos-install-config
export NIX_CONFIG="experimental-features = nix-command flakes"

say() { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
die() {
  printf '\033[1;31merror:\033[0m %s\n' "$*" >&2
  exit 1
}
ask() {
  local reply
  read -rp "$1${2:+ [$2]}: " reply </dev/tty
  printf '%s' "${reply:-${2:-}}"
}
confirm() { [[ "$(ask "$1 (y/N)")" == [yY]* ]]; }

[[ $EUID -eq 0 ]] || die "run as root (sudo)"
[[ -e /etc/NIXOS ]] || die "this is not NixOS"
curl -fsI https://cache.nixos.org >/dev/null ||
  die "no network. Wi-Fi: nmcli device wifi connect <ssid> --ask"

# The ISO runs from a tmpfs root with the image mounted on /iso.
if [[ -d /iso || "$(findmnt -no FSTYPE /)" == tmpfs ]]; then
  mode=iso
  root=/mnt
  say "Running from the live ISO: installing to /mnt"
else
  mode=installed
  root=
  say "Running on an installed system: replacing /etc/nixos"
fi

if ! command -v git >/dev/null; then
  say "Fetching git"
  PATH="$(nix build --no-link --print-out-paths nixpkgs#git)/bin:$PATH"
fi

say "Cloning $repo"
rm -rf "$work"
git clone -q "$repo" "$work"
cd "$work"

# --- Host
hosts=$(find modules/hosts -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort)
echo "Hosts in the flake: $(echo "$hosts" | tr '\n' ' ')"
host=$(ask "Host to install (an existing name, or a new one)")
[[ "$host" =~ ^[a-z][a-z0-9-]*$ ]] || die "host names are lowercase letters, digits and -"

if ! grep -qx "$host" <<<"$hosts"; then
  say "Scaffolding the new host $host"
  user=$(ask "Username")
  [[ "$user" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "invalid username"
  width=$(ask "Screen width in logical pixels (blank if unknown)" "")
  gitName=$(ask "Git name" "McKaigne")
  gitEmail=$(ask "Git email" "abellorchristian2007@gmail.com")
  state=$(nixos-version | cut -d. -f1,2)
  mkdir -p "modules/hosts/$host/displays"
  cat >"modules/hosts/$host/default.nix" <<EOF
{
  inputs,
  config,
  ...
}: let
  m = config.flake.modules;
  mkHost = import ../_mkHost.nix {inherit inputs m;};
in {
  flake.nixosConfigurations.$host = mkHost "$host" {
    username = "$user";
    hostname = "$host";
    stateVersion = "$state";
    system = "x86_64-linux";

    desktop = "umbriel";${width:+
    screenWidth = $width;}

    git = {
      name = "$gitName";
      email = "$gitEmail";
    };
  };

  flake.modules.nixos.host-$host = {
    imports = with m.nixos; [
      $host-hardware
    ];
  };
}
EOF
  # Umbriel lays out unknown outputs on its own; tune them here later.
  cat >"modules/hosts/$host/displays/umbriel.nix" <<EOF
{
  flake.modules.homeManager."host-$host-display-umbriel" = {};
}
EOF
fi

# --- Disk (live ISO only)
if [[ $mode == iso ]]; then
  if mountpoint -q /mnt && confirm "Use the filesystems already mounted on /mnt?"; then
    mountpoint -q /mnt/boot || die "/mnt/boot isn't mounted; mount the EFI partition there"
  else
    lsblk -dpno NAME,SIZE,MODEL,TYPE | awk '$NF == "disk"' | grep -v '/dev/loop'
    disk=$(ask "Disk to ERASE and install on (e.g. /dev/nvme0n1)")
    [[ -b "$disk" ]] || die "$disk is not a block device"
    [[ "$(ask "Everything on $disk will be lost. Type the disk again to confirm")" == "$disk" ]] ||
      die "not confirmed; nothing was touched"

    say "Partitioning $disk: 1 GiB EFI, the rest ext4"
    umount -R /mnt 2>/dev/null || true
    wipefs -af "$disk"
    parted -s "$disk" -- mklabel gpt \
      mkpart ESP fat32 1MiB 1GiB set 1 esp on \
      mkpart nixos ext4 1GiB 100%
    udevadm settle
    # nvme0n1 → nvme0n1p1, sda → sda1
    p=$disk
    [[ "$disk" =~ [0-9]$ ]] && p=${disk}p
    mkfs.fat -F 32 -n BOOT "${p}1"
    mkfs.ext4 -F -L nixos "${p}2"
    udevadm settle
    mount -o noatime "${p}2" /mnt
    mkdir -p /mnt/boot
    mount -o fmask=0077,dmask=0077 "${p}1" /mnt/boot
  fi
fi

# --- Hardware: this machine's disks, kernel modules and firmware
say "Generating modules/hosts/$host/hardware.nix"
hardware=$(nixos-generate-config ${root:+--root "$root"} --show-hardware-config)
{
  echo "{"
  echo "  flake.modules.nixos.$host-hardware ="
  # Its comments point at configuration.nix, which this flake doesn't use.
  grep -v '^ *#' <<<"$hardware" | cat -s | sed 's/^./    &/'
  echo "  ;"
  echo "}"
} >"modules/hosts/$host/hardware.nix"

# Flakes only see tracked files.
git add -A

say "Evaluating $host"
attr=".#nixosConfigurations.$host.config"
user=$(nix eval --raw "$attr.workstation.username")
substituters=$(nix eval --raw "$attr.nix.settings.substituters" --apply toString)
keys=$(nix eval --raw "$attr.nix.settings.trusted-public-keys" --apply toString)
caches=(--option extra-substituters "$substituters" --option extra-trusted-public-keys "$keys")

# --- Install
target="$root/etc/nixos"
if [[ -e "$target" ]]; then
  backup="$target.pre-install-$(date +%Y%m%d-%H%M%S)"
  say "Moving the existing $target to $backup"
  mv "$target" "$backup"
fi
mkdir -p "$(dirname "$target")"
cp -a "$work" "$target"
cd "$target"

if [[ $mode == iso ]]; then
  say "Installing (this takes a while)"
  nixos-install --root /mnt --flake "$target#$host" --no-root-passwd "${caches[@]}"
  say "Password for $user"
  until nixos-enter --root /mnt -c "passwd $user" </dev/tty; do :; done
  nixos-enter --root /mnt -c "chown -R $user:wheel /etc/nixos"
else
  say "Switching to $host (this takes a while)"
  nixos-rebuild switch --flake "$target#$host" "${caches[@]}"
  say "Password for $user"
  until passwd "$user" </dev/tty; do :; done
  chown -R "$user:wheel" /etc/nixos
fi

rm -rf "$work"
say "Done. Reboot into the greeter, then:"
cat <<EOF
  - sudo tailscale up            join the tailnet (ssh and Syncthing ride on it)
  - cd /etc/nixos && git diff    review the regenerated hardware.nix, then commit
  - this machine has a new SSH host key and Syncthing ID: update
    modules/system/deploy/_keys.nix and modules/system/syncthing.nix
EOF
