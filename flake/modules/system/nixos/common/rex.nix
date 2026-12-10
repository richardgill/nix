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

    # Home Manager's unit links are wiped on reboot; the user manager needs Rex before activation.
    systemd.user.services.rex = rex.service // {
      # Preserve the user manager's PATH instead of replacing it with systemd's service tools.
      enableDefaultPath = false;
      # Updating the unit must not end running Rex sessions.
      restartIfChanged = false;
    };
  };
}
