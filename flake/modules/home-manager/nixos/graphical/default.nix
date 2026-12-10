{ config, ... }:
{
  imports = [
    ../headless
    ../../shared/graphical
    ./file-roller.nix
    ./mako.nix
    ./mimetypes.nix
    ./packages.nix
    ./satty.nix
    ./swayosd.nix
    ./walker/walker.nix
    ./waybar/waybar.nix
    ./webapps.nix
    ./niri
  ];

  home.file.".local/share/com.pais.handy/settings_store.json".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/code/nix-private/out-of-store-config/handy/settings_store.json";

  # Auto-restart changed services on switch (default: "suggest" only prints hints)
  systemd.user.startServices = "sd-switch";
}
