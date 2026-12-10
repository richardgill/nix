{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.custom) devForwarding;
  inherit (devForwarding) hostnamePorts localhostPorts;
  target = devForwarding.rex;
  ports = lib.unique (hostnamePorts ++ localhostPorts);
  forwardArgs = lib.concatMap (
    port:
    let
      number = toString port;
      host = if builtins.elem port localhostPorts then "127.0.0.1" else target.remoteHostname;
    in
    [
      "-L"
      "127.0.0.1:${number}:${host}:${number}"
    ]
  ) ports;

  rexExe = lib.getExe inputs.rex.packages.${pkgs.stdenv.hostPlatform.system}.rex;
  jq = lib.getExe pkgs.jq;
  start = pkgs.writeShellScript "rex-dev-forwards" ''
    set -euo pipefail
    rex=(${rexExe} --autostart=false -S ${lib.escapeShellArg target.server})
    session_id=$("''${rex[@]}" ls --json |
      ${jq} -er 'first(.sessions[]? | select(.label == "code") | .session_id) // ""')
    # The session picker creates this workspace with the server's code directory.
    [[ -n "$session_id" ]] || exit 0

    exec "''${rex[@]}" forward new --session "$session_id" ${lib.escapeShellArgs forwardArgs}
  '';
in
{
  options.custom.devForwarding.rex = {
    server = lib.mkOption {
      type = lib.types.nonEmptyStr;
      description = "Rex server address to connect to for development port forwarding.";
    };
    remoteHostname = lib.mkOption {
      type = lib.types.nonEmptyStr;
      description = "Destination for hostnamePorts, resolved from the Rex server.";
    };
  };

  config.launchd.agents.rex-dev-forwards = lib.mkIf (ports != [ ]) {
    enable = true;
    config = {
      ProgramArguments = [ "${start}" ];
      KeepAlive = true;
      ThrottleInterval = 15;
      ProcessType = "Background";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/rex-dev-forwards.log";
    };
  };
}
