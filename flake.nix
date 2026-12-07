{
  description = "Low-resource NixOS XFCE VM for SonicWall VPN access (UTM, aarch64)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.05";

  outputs = { self, nixpkgs, ... }:
    let
      system = "aarch64-linux";
    in
    {
      nixosConfigurations.vpnvm = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          ./hardware.nix
          ./configuration.nix
          ./modules/netextender.nix
        ];
      };

      # Bootable qcow2 disk image to import into UTM (upstream image builder).
      packages.${system}.image =
        self.nixosConfigurations.vpnvm.config.system.build.images.qemu-efi;
    };
}
