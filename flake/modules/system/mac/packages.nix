{
  config,
  inputs,
  lib,
  pkgs,
  vars,
  ...
}:
let
  sharedPackages = import ../shared/headless/packages.nix { inherit pkgs; };
in
{
  imports = [
    inputs.nix-homebrew.darwinModules.nix-homebrew
  ];

  # terminal-notifier: clickable notifications sent from Linux boxes by ~/Scripts/client-notify
  environment.systemPackages = sharedPackages.packages ++ [ pkgs.terminal-notifier ];

  nix-homebrew = {
    enable = true;
    enableRosetta = true;
    user = vars.userName;
    mutableTaps = false;
    taps = {
      "homebrew/homebrew-bundle" = inputs.homebrew-bundle;
      "homebrew/homebrew-cask" = inputs.homebrew-cask;
      "homebrew/homebrew-core" = inputs.homebrew-core;
    };
  };

  homebrew = {
    enable = true;
    global = {
      autoUpdate = true;
    };
    onActivation = {
      autoUpdate = false;
      upgrade = false;
      cleanup = lib.mkDefault "zap";
    };
    brews = [
    ];
    taps = builtins.attrNames config.nix-homebrew.taps;
    # Installing desktop applications via nix puts them in a symlinked folder "~/Applications/Nix Apps" this stops spotlight and many other things (permissions?) from working. So we install them via brew instead
    casks = [
      "1password"
      "android-studio"
      "blender"
      "chatgpt"
      "codex-app"
      "cursor"
      "figma"
      "firefox"
      "ghostty"
      "google-chrome"
      "hammerspoon"
      "handy"
      "lunar"
      "screen-studio"
      "slack"
      "sol"
      "stats"
      "tailscale-app"
      "todoist-app"
      "visual-studio-code"
      "vlc"
    ];
    masApps = {
    };
  };

  system.activationScripts.extraActivation.text = ''
    if ! xcode-select -p &> /dev/null; then
      echo "⚠️  Xcode Command Line Tools not found"
      echo "Please install them using: xcode-select --install"
      exit 1
    fi
    if ! /usr/sbin/pkgutil --pkg-info com.apple.pkg.RosettaUpdateAuto >/dev/null 2>&1; then
      softwareupdate --install-rosetta --agree-to-license
    fi
  '';
}
