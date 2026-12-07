{ pkgs, ... }:

let
  netextender = pkgs.callPackage ../pkgs/netextender.nix { };
  # Path the vendor binaries expect.
  nxDir = "/usr/local/netextender";
in
{
  nixpkgs.config.allowUnfreePredicate = pkg: (pkg.pname or "") == "netextender";

  environment.systemPackages = [
    netextender # nxcli, NetExtender GUI, desktop entry
    pkgs.wireguard-tools
    pkgs.iproute2
  ];

  # NetExtender 10.x builds a WireGuard/tun tunnel.
  boot.kernelModules = [ "tun" "wireguard" ];

  # The binaries hardcode /usr/local/netextender.
  systemd.tmpfiles.rules = [
    "d /usr/local 0755 root root -"
    "L+ ${nxDir} - - - - ${netextender}/libexec/netextender"
  ];

  # Replaces the NEService.service shipped in the tarball.
  systemd.services.NEService = {
    description = "SonicWall NetExtender Service";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    path = [
      pkgs.bash
      pkgs.coreutils
      pkgs.iproute2
      pkgs.iptables
      pkgs.openresolv
      pkgs.wireguard-tools
    ];
    serviceConfig = {
      ExecStart = "${nxDir}/NEService";
      Restart = "on-failure";
      KillMode = "process";
    };
  };
}
