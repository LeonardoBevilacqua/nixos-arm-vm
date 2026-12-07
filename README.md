# vpnvm: low-resource NixOS XFCE VM for SonicWall VPN

aarch64 NixOS guest for Apple Silicon Macs, run with QEMU from Nix. XFCE, Firefox, NetworkManager.
NetExtender is added in phase 2 (see below). Idle RAM is about 560 MB free of 2 GB.

## One-time: aarch64-linux builder on the Mac

The Mac cannot build Linux derivations itself. Run a builder VM and point Nix at it.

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

## Known issues

- Nix on the Mac prints SSL warnings for `cache.nixos.org` (unknown local CA, probably a proxy).
  Builds still work, slower. Fix by setting `ssl-cert-file = /path/to/ca-bundle.pem` in `/etc/nix/nix.conf`.
- The `nix run` builder creates `keys/` and `nixos.qcow2` in the directory it is started from.

## Phase 2: NetExtender (not done)

Needs the SonicWall aarch64 `.tgz` (login-gated download). Will be packaged in `pkgs/netextender.nix`.
