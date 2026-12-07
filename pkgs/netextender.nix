{ lib
, stdenv
, autoPatchelfHook
, makeWrapper
, gtk3
, glib
, webkitgtk_4_1
, libsoup_3
}:

# SonicWall NetExtender 10.3.6-39 (Linux aarch64 tarball, login-gated download).
# The binaries hardcode /usr/local/netextender; the NixOS module links that
# path to $out/libexec/netextender.
stdenv.mkDerivation {
  pname = "netextender";
  version = "10.3.6-39";

  src = ../NetExtender-linux-arm64-10.3.6-39.tar.gz;
  sourceRoot = "netextender";

  nativeBuildInputs = [ autoPatchelfHook makeWrapper ];
  buildInputs = [
    stdenv.cc.cc.lib # libgcc_s, libstdc++
    gtk3
    glib
    webkitgtk_4_1
    libsoup_3
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    dir=$out/libexec/netextender
    mkdir -p $dir $out/bin $out/share/applications $out/share/pixmaps

    # Only the webkit2gtk-4.1 GUI is shipped (4.0 is gone from nixpkgs).
    install -m755 NEService nxcli wireguard-go wg wg-quick $dir/
    install -m755 NetExtender_webkit2_41 $dir/NetExtender
    install -m755 autoUpgrader_webkit2_41 $dir/autoUpgrader
    install -m644 nx-icon.png $dir/
    cp -r locales $dir/
    echo tar > $dir/method

    ln -s $dir/nxcli $out/bin/nxcli
    makeWrapper $dir/NetExtender $out/bin/NetExtender \
      --prefix XDG_DATA_DIRS : ${gtk3}/share/gsettings-schemas/${gtk3.name}

    install -m644 nx-icon.png $out/share/pixmaps/netextender.png
    cat > $out/share/applications/com.sonicwall.NetExtender.desktop <<EOF
    [Desktop Entry]
    Categories=Network;
    Exec=$out/bin/NetExtender
    Icon=netextender
    Name=SonicWall NetExtender
    Terminal=false
    Type=Application
    StartupWMClass=NetExtender
    EOF

    runHook postInstall
  '';

  meta = {
    description = "SonicWall NetExtender SSL-VPN client (aarch64)";
    homepage = "https://www.sonicwall.com";
    license = lib.licenses.unfree;
    platforms = [ "aarch64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
