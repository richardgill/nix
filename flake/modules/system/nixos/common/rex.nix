{
  config,
  inputs,
  lib,
  pkgs,
  vars,
  ...
}:
let
  rex = import ../../../../utils/rex-user-service.nix {
    inherit (config.home-manager.users.${vars.userName}) home;
    inherit (config.custom.rex) tailscaleHostname;
    inherit inputs lib pkgs;
  };
in
{
  inherit (rex) options;

  config = {
    # Start the personal user manager at boot and keep it after logout.
    users.users.${vars.userName}.linger = true;

    # Keep the Rex unit outside Home Manager so it survives an impermanent reboot.
    systemd.user.services.rex = rex.service // {
      # User activation installs the shell startup files before Rex restores tabs.
      wants = [ "nixos-activation.service" ];
      after = [ "nixos-activation.service" ];
      # Preserve the user manager's PATH instead of replacing it with systemd's service tools.
      enableDefaultPath = false;
      # Updating the unit must not end running Rex sessions.
      restartIfChanged = false;
    };
  };
}
