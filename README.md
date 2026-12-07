# vpnvm: low-resource NixOS XFCE VM for SonicWall VPN

aarch64 NixOS guest for Apple Silicon Macs, run with QEMU from Nix. XFCE, Firefox, NetworkManager,
and the SonicWall NetExtender client (packaged from the vendor tarball). Idle RAM is about 560 MB free of 2 GB
(measured before NetExtender was added).

## Layout

| File | Purpose |
|------|---------|
| `flake.nix` | Inputs (nixpkgs 25.05), `nixosConfigurations.vpnvm`, `packages.aarch64-linux.image` |
| `hardware.nix` | UEFI boot, virtio modules, qemu guest agent |
| `configuration.nix` | XFCE + LightDM autologin, user `vpn`, low-resource tuning |
| `modules/netextender.nix` | NEService systemd unit, `/usr/local/netextender` link, `tun`/`wireguard` modules |
| `pkgs/netextender.nix` | Packages the vendor tarball with `autoPatchelfHook` |
| `NetExtender-linux-arm64-10.3.6-39.tar.gz` | Vendor download (see below) |
| `run-vm.sh` | Boots the image with QEMU from Nix |

## NetExtender tarball

The tarball is a login-gated SonicWall download, committed to the repo so the flake can see it
(a flake only sees git-tracked files; `git add` it after downloading).

- Use the **ARM TGZ 64-Bit** build: `NetExtender-linux-arm64-<version>.tar.gz`.
- Caveat: the SonicWall site served the **amd64** build for the ARM link. Check the download with
  `tar -xzf` into an empty directory and `file netextender/nxcli`; it must say `ARM aarch64`, not `x86-64`.
- To upgrade, drop in the new tarball and update `version` and `src` in `pkgs/netextender.nix`.

## One-time: aarch64-linux builder

The image is an `aarch64-linux` build, so the host needs a way to build Linux derivations.
Pick the section that matches your host.

### Linux host

- **aarch64 Linux**: nothing to set up; Nix builds natively.
- **x86_64 NixOS**: emulate aarch64 with binfmt (builds are slow, since everything runs under QEMU user-mode):
  ```nix
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  ```
  Then `sudo nixos-rebuild switch`. This also adds `aarch64-linux` to `extra-platforms`.
- **x86_64 non-NixOS**: install `qemu-user-static` with its binfmt registration, add
  `extra-platforms = aarch64-linux` to `/etc/nix/nix.conf`, and restart `nix-daemon`.
- Alternative on any host: use a remote aarch64 machine through `builders` in `nix.conf`.

### macOS host (workaround)

macOS cannot build Linux derivations itself, so run a builder VM and point Nix at it.

1. Start it from a separate directory, in its own terminal, and leave it running:
   ```
   mkdir -p ~/.linux-builder && cd ~/.linux-builder
   nix run --impure --expr '
     (builtins.getFlake "nixpkgs").legacyPackages.aarch64-darwin.darwin.linux-builder.override {
       modules = [ { virtualisation.darwin-builder.diskSize = 40 * 1024;
                     virtualisation.darwin-builder.memorySize = 4 * 1024; } ];
     }'
   ```
   The default 20 GB disk is too small: the image build fails with "No space left on device".
2. Register it with Nix (official installer, not nix-darwin):
   ```
   sudo tee /etc/nix/machines <<'EOF'
   ssh-ng://builder@linux-builder aarch64-linux /etc/nix/builder_ed25519 4 1 kvm,benchmark,big-parallel - -
   EOF

   sudo tee /etc/ssh/ssh_config.d/100-linux-builder.conf <<'EOF'
   Host linux-builder
     Hostname localhost
     Port 31022
     StrictHostKeyChecking no
     UserKnownHostsFile /dev/null
   EOF

   sudo tee -a /etc/nix/nix.conf <<'EOF'
   builders = @/etc/nix/machines
   trusted-users = root <your-user>
   EOF

   sudo launchctl kickstart -k system/org.nixos.nix-daemon
   ```
   `/etc/nix/builder_ed25519` is the key the builder generates on first start. If the builder is
   recreated and builds fail with ssh errors, copy its new `keys/builder_ed25519` there.
   With nix-darwin, `nix.linux-builder.enable = true;` replaces all of this.

## Build the image

Do not pass `--system`: the flake pins `aarch64-linux`, and the flag would make Nix try to build locally.
New files must be `git add`ed first (flakes only see tracked files).

```
nix flake check
nix build .#packages.aarch64-linux.image
```

The qcow2 (about 6 GB) ends up under `result/`.

## Run the VM

```
bash run-vm.sh
```

- First run copies `result/*.qcow2` to `vpnvm.qcow2` (a writable copy).
- After rebuilding the image, `rm vpnvm.qcow2` so the new one is copied. Changes made inside the VM are lost.
- QEMU comes from Nix (`nixpkgs#qemu`), with HVF acceleration, 2 CPUs, 2 GB RAM.
- Override with `VM_MEM=3072 VM_CPUS=4 bash run-vm.sh`.
- LightDM autologs in as `vpn`, password `vpn`. Run `passwd` after the first login.
- SSH: `ssh -p 2222 vpn@localhost` (key-only; add a key in `configuration.nix` first).
- The mouse is captured by the QEMU window; release it with `Ctrl+Option+G`.
- No clipboard sharing or auto-resize (those need SPICE, not available in the plain QEMU window).

## Update the VM from inside

Rebuild the image for a clean start, or copy this repo into the VM and run:

```
sudo nixos-rebuild switch --flake .#vpnvm
```

## Porting to x86_64 (not implemented)

The repo currently builds and runs `aarch64-linux` only. To build and run an `x86_64-linux` guest on an
x86_64 host (Linux, or an Intel Mac), make these changes in order. Do not run the x86 guest on an Apple
Silicon Mac: QEMU would emulate the whole CPU with no acceleration, and the desktop would be very slow.

1. **`hardware.nix`**: remove the hardcoded `nixpkgs.hostPlatform = "aarch64-linux";` and let the flake's
   `system` set it. The virtio modules and systemd-boot UEFI setup already work on x86.
2. **NetExtender tarball**: download `NetExtender-linux-amd64-<version>.tar.gz` from SonicWall into the repo and
   `git add` it. Same layout as the arm64 archive; check with `file netextender/nxcli` (must say `x86-64`).
3. **`pkgs/netextender.nix`**: pick the tarball by `stdenv.hostPlatform.system` (arm64 file or amd64 file),
   and add `x86_64-linux` to `meta.platforms`. `autoPatchelfHook` handles the different loader.
4. **`flake.nix`**: build for both systems. Use a small `forAllSystems` over
   `[ "aarch64-linux" "x86_64-linux" ]` to produce `nixosConfigurations.vpnvm-<arch>` and
   `packages.<system>.image`. Then build with:
   ```
   nix build .#packages.x86_64-linux.image
   ```
5. **Builder**: an x86_64 Linux host builds natively, so no builder is needed. An Intel Mac needs the same
   builder setup as above, but for `x86_64-linux`.
6. **`run-vm.sh`**: pick the arch from `uname -m` and use these QEMU settings for x86:
   - `qemu-system-x86_64` with `-machine q35`
   - OVMF firmware from `pkgs.OVMF.fd`, passed with `-bios`
   - `-accel kvm` on Linux, or `-accel hvf` on an Intel Mac
   - `-display gtk` on Linux (`cocoa` stays for macOS)
7. **Verify**: boot it, then check autologin into XFCE, Firefox, `systemctl status NEService`, and idle RAM
   (`free -m`). The aarch64 numbers above (about 560 MB free of 2 GB) were measured on arm64 and may differ.

## Known issues

- The `nix run` builder creates `keys/` and `nixos.qcow2` in the directory it is started from; start it from `~/.linux-builder`.
- `/usr/local/netextender` is a symlink into the read-only Nix store. It works for connecting; anything the
  vendor tools try to write there (for example the built-in upgrader) fails.
- The default password `vpn` and the key-only SSH setup are placeholders; change them before exposing the VM.
