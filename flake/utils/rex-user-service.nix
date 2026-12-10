{
  home,
  inputs,
  lib,
  pkgs,
  tailscaleHostname,
}:
let
  rex = inputs.rex.packages.${pkgs.stdenv.hostPlatform.system}.rex;
  serverArgs = [
    "server"
    "run"
  ]
  ++ lib.optionals (tailscaleHostname != null) [
    "--tailscale"
    "--tailscale-hostname"
    tailscaleHostname
  ];
  start = pkgs.writeShellScript "rex-server" ''
    # Shells and agents started by the server need the mise shims and the user profile.
    export PATH="${home.homeDirectory}/.local/share/mise/shims:${home.homeDirectory}/.local/bin:${home.profileDirectory}/bin''${PATH:+:$PATH}:/nix/var/nix/profiles/default/bin"
    exec ${lib.getExe rex} ${lib.escapeShellArgs serverArgs}
  '';
in
{
  options.custom.rex.tailscaleHostname = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Name of the built-in Tailscale node for the personal Rex server. Null keeps Rex local-only.";
  };

  service = {
    description = "Rex personal server";
    unitConfig.ConditionUser = home.username;
    serviceConfig = {
      Type = "notify";
      # Keep the default private Unix socket and state paths used by the CLI.
      ExecStart = start;
      # Rex exits 0 on `rex server stop`; only `systemctl --user stop rex` should keep it down.
      Restart = "always";
      RestartSec = "5s";
      OOMPolicy = "continue";
      # Agent sessions share this cgroup, so a systemd-oomd kill would take them all down. Only honoured for memory pressure, not swap.
      ManagedOOMPreference = "avoid";
      # Let Rex save its sessions before systemd signals the terminal processes.
      KillMode = "mixed";
    };
    wantedBy = [ "default.target" ];
  };
}
