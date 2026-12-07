{ lib, modulesPath, ... }:

{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  # UEFI boot (UTM, Apple Virtualization/QEMU). mkDefault so the image
  # generator can override these when building the qcow2.
  boot.loader.systemd-boot.enable = lib.mkDefault true;
  boot.loader.efi.canTouchEfiVariables = lib.mkDefault false;
  boot.initrd.availableKernelModules = [
    "virtio_pci"
    "virtio_blk"
    "virtio_scsi"
    "virtio_net"
    "virtio_gpu"
    "usbhid"
  ];

  fileSystems."/" = lib.mkDefault {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = lib.mkDefault {
    device = "/dev/disk/by-label/ESP";
    fsType = "vfat";
  };

  # Guest integration: shutdown from host, clipboard sharing, window resize.
  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;

  nixpkgs.hostPlatform = "aarch64-linux";
}
