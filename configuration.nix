{ pkgs, ... }:

{
  system.stateVersion = "25.05";
  networking.hostName = "vpnvm";
  time.timeZone = "UTC";
  i18n.defaultLocale = "en_US.UTF-8";

  # --- Desktop: XFCE with autologin ---
  services.xserver = {
    enable = true;
    desktopManager.xfce.enable = true;
    displayManager.lightdm.enable = true;
    excludePackages = [ pkgs.xterm ];
  };
  services.displayManager = {
    defaultSession = "xfce";
    autoLogin = {
      enable = true;
      user = "vpn";
    };
  };

  # --- Networking ---
  networking.networkmanager.enable = true;
  programs.nm-applet.enable = true;

  # --- User ---
  users.users.vpn = {
    isNormalUser = true;
    initialPassword = "vpn"; # change after first login with `passwd`
    extraGroups = [ "wheel" "networkmanager" ];
    # openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAA..." ];
  };

  # SSH for management, key-only (add a key above to use it).
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
  };

  # --- Packages ---
  environment.systemPackages = with pkgs; [
    firefox
    xfce.xfce4-terminal
    curl
    iproute2
  ];

  # --- Low-resource tuning ---
  zramSwap.enable = true;
  boot.tmp.useTmpfs = true;
  documentation.enable = false;
  documentation.nixos.enable = false;
  services.printing.enable = false;
  hardware.bluetooth.enable = false;
  services.pulseaudio.enable = false;
  security.rtkit.enable = false;
  environment.xfce.excludePackages = with pkgs.xfce; [
    xfce4-notifyd
    xfce4-screenshooter
    xfce4-taskmanager
    parole
    ristretto
    mousepad
  ];

  nix = {
    settings.auto-optimise-store = true;
    settings.experimental-features = [ "nix-command" "flakes" ];
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };
}
