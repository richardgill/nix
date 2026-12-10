# Shared template builder - creates the builtTemplates derivation
# Import this from other modules that need access to built templates
{
  lib,
  pkgs,
  config,
  inputs,
}:
let
  flakeRoot = ../../../../.;

  # Import shared template config
  templateData = import ../../../../utils/template-config.nix {
    inherit lib pkgs config;
  };

  # Build templates as a Nix derivation (runs at eval time)
  builtTemplates = pkgs.stdenv.mkDerivation {
    name = "dot-files-templates";
    src = lib.fileset.toSource {
      root = flakeRoot;
      fileset = lib.fileset.unions [
        (flakeRoot + "/modules/home-manager/dot-files")
        (flakeRoot + "/template-builder/build-templates.bundle.mjs")
      ];
    };

    nativeBuildInputs = [ pkgs.nodejs_24 ];

    # Write data as JSON file
    passAsFile = [ "dataJson" ];
    dataJson = builtins.toJSON templateData;

    buildPhase = ''
      cd template-builder
      node ./build-templates.bundle.mjs \
        --data-file $dataJsonPath \
        --outDir $out \
        --external-skill gh-stack=${inputs.gh-stack}/skills/gh-stack \
        --external-skill-overlay gh-stack=../modules/home-manager/dot-files/ai-agents/shared/skill-overlays/gh-stack/SKILL.md.hbs
    '';

    # buildPhase writes directly to $out, no installPhase needed
    dontInstall = true;
  };

in
{
  inherit builtTemplates templateData;
}
