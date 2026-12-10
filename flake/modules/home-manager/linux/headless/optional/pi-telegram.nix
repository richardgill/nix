{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;
  inherit
    (import ../pi-bot-service.nix {
      inherit
        config
        inputs
        lib
        pkgs
        ;
    })
    mkPiBotService
    ;
  checkout = "${home}/code/pi-extensions/main";
  tokenFile = config.sops.secrets.telegram-bot-token.path;
  extension = "${checkout}/extensions/telegram/src/index.ts";
  systemctl = "${config.systemd.user.systemctlPath} --user";
in
{
  sops.secrets.telegram-bot-token = { };

  home.file = {
    ".pi/agent/extension-config/telegram.jsonc".text = builtins.toJSON {
      botTokenFile = tokenFile;
      allowedUserId = 7743550827;
    };
  };

  systemd.user.services.pi-telegram = mkPiBotService {
    name = "pi-telegram";
    label = "Telegram";
    systemPrompt = "${home}/code/nix-private/out-of-store-config/ai-agents/pi/bridge-system.md";
    # Home Manager can activate before impermanence mounts the workspace.
    persistent = true;
    extraDependencies = [ "sops-nix.service" ];
    preflight = ''
      [[ -r ${lib.escapeShellArg tokenFile} ]] || fail "waiting for the SOPS bot token"
      [[ -d "${checkout}/node_modules/tsx" ]] || fail "run pnpm install --frozen-lockfile in ${checkout}"
      [[ -r ${lib.escapeShellArg extension} ]] || fail "missing the Telegram extension at ${extension}"
    '';
    piArgs = [
      "--tools"
      "read,bash,codemode,telegram_attach"
      "-e"
      extension
    ];
  };

  # Impermanence wipes the home unit links at boot. Home Manager restores them,
  # but skips starting units if the lingered user manager is still "starting".
  # The shared SOPS activation already reloads the unit links and queues SOPS.
  home.activation.startPiTelegram = lib.hm.dag.entryAfter [ "sops-nix" ] ''
    if ${systemctl} show-environment >/dev/null 2>&1; then
      run ${systemctl} --no-block start pi-telegram.service
    fi
  '';
}
