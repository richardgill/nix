{
  config,
  inputs,
  lib,
  pkgs,
}:
let
  home = config.home.homeDirectory;
  workspace = "${home}/.local/share/pi-bot";
  workspaceSettings = pkgs.writeText "pi-bot-settings.json" (
    builtins.toJSON { compaction.enabled = true; }
  );
  rex = inputs.rex.packages.${pkgs.stdenv.hostPlatform.system}.rex;
  systemctl = "${config.systemd.user.systemctlPath} --user";
  quote = lib.escapeShellArg;
in
{
  mkPiBotService =
    {
      name,
      label,
      systemPrompt,
      persistent ? false,
      extraDependencies ? [ ],
      preflight,
      launchEnv ? "",
      piArgs,
    }:
    let
      stateDir = "${home}/.local/state/${name}";
      dependencies = [ "rex.service" ] ++ extraDependencies;
      mountpoint = lib.getExe' pkgs.util-linux "mountpoint";
      checkMounts = lib.optionalString persistent ''
        if ! ${mountpoint} -q ${quote workspace} || ! ${mountpoint} -q ${quote stateDir}; then
          echo "${name}: waiting for the persistent workspace and cursor mounts" >&2
          exit 1
        fi
      '';
      startPi = pkgs.writeShellScript "${name}-session" ''
        set -euo pipefail
        ${checkMounts}
        ${launchEnv}
        export XDG_STATE_HOME="$HOME/.local/state"
        cd ${quote workspace}
        if [[ -L .pi || -L .pi/sessions ]]; then
          echo "${name}: the private session directory must not be a symlink" >&2
          exit 1
        fi
        ${pkgs.coreutils}/bin/mkdir -p .pi/sessions
        ${pkgs.coreutils}/bin/chmod 0700 .pi/sessions
        ${pkgs.coreutils}/bin/ln -sfnT ${workspaceSettings} .pi/settings.json
        ${pkgs.coreutils}/bin/ln -sfnT ${quote systemPrompt} .pi/APPEND_SYSTEM.md
        exec ${quote "${home}/Scripts/pi"} --approve --session-dir "$PWD/.pi/sessions" --continue \
          ${lib.escapeShellArgs piArgs}
      '';
      launch = pkgs.writeShellScript "${name}-terminal" ''
        set -euo pipefail
        umask 077
        # A Rex snapshot must not revive a poller after an explicit service stop.
        ${systemctl} is-active --quiet ${name}.service
        exec ${lib.getExe' pkgs.util-linux "flock"} --nonblock --close "$XDG_RUNTIME_DIR/${name}.lock" ${startPi}
      '';
      supervisor = pkgs.writeShellApplication {
        name = "${name}-supervisor";
        runtimeInputs = [
          rex
          pkgs.coreutils
          pkgs.jq
          pkgs.util-linux
        ];
        text = ''
          name=${quote name}
          tab_label=${quote label}
          workspace=${quote workspace}
          state_dir=${quote stateDir}
          launcher=${launch}
          ${checkMounts}
          preflight() {
            ${preflight}
          }
        ''
        + builtins.readFile ./pi-bot-supervisor.sh;
      };
    in
    {
      Unit = {
        Description = "Pi ${label} bridge in Rex";
        Wants = dependencies;
        After = dependencies;
        StartLimitIntervalSec = 0;
      };
      Service = {
        ExecStart = lib.getExe supervisor;
        Restart = "always";
        RestartSec = "10s";
        # Let the supervisor finish an in-flight tab creation before cleaning up.
        KillMode = "mixed";
      };
      Install.WantedBy = [ "default.target" ];
    };
}
