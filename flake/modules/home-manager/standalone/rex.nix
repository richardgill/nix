{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  rex = import ../../../utils/rex-user-service.nix {
    inherit (config) home;
    inherit (config.custom.rex) tailscaleHostname;
    inherit inputs lib pkgs;
  };
in
{
  inherit (rex) options;

  config.systemd.user.services.rex = {
    Unit = rex.service.unitConfig // {
      Description = rex.service.description;
      # Updating the unit must not end running Rex sessions.
      X-SwitchMethod = "keep-old";
    };
    Service = rex.service.serviceConfig;
    Install.WantedBy = rex.service.wantedBy;
  };
}
