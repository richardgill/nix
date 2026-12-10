{
  config,
  lib,
  ...
}:
let
  cfg = config.custom.aiAgents.pi;
  catalog = (builtins.fromJSON (builtins.readFile ./mcp.json)).mcpServers;
  modelIdPattern = "([^/]+)/(.+)";

  # Plain options (not a submodule) so mkDefault pushes down per field and machines can override one field.
  profileOptions = default: {
    model = lib.mkOption {
      type = lib.types.strMatching modelIdPattern;
      default = default.model;
      description = "Pi model ID in provider/model form.";
    };
    thinkingLevel = lib.mkOption {
      type = lib.types.enum [
        "off"
        "minimal"
        "low"
        "medium"
        "high"
        "xhigh"
        "max"
      ];
      default = default.thinkingLevel;
      description = "Pi thinking level for this profile.";
    };
  };

  defaultProfiles = {
    economical = {
      model = "openai/gpt-5.6-luna";
      thinkingLevel = "medium";
    };
    balanced = {
      model = "openai/gpt-5.6-terra";
      thinkingLevel = "medium";
    };
    strong = {
      model = "openai/gpt-6.2-sol";
      thinkingLevel = "high";
    };
    xstrong = {
      model = "openai/gpt-6.2-astra";
      thinkingLevel = "medium";
    };
  };

  renderPreset =
    name:
    let
      profile = cfg.profiles.${name};
      parts = builtins.match modelIdPattern profile.model;
    in
    {
      provider = builtins.elemAt parts 0;
      model = builtins.elemAt parts 1;
      inherit (profile) thinkingLevel;
    };
in
{
  # Templates, skills, and presets refer to profiles by name, so every machine defines all of them.
  options.custom.aiAgents.pi.profiles = lib.mapAttrs (_: profileOptions) defaultProfiles;

  options.custom.aiAgents.pi.presets = lib.mkOption {
    type = lib.types.listOf (lib.types.enum (builtins.attrNames defaultProfiles));
    default = [
      "strong"
      "xstrong"
    ];
    description = "Profiles cycled with ctrl+p and scoped for Pi startup; the first is the startup fallback.";
  };

  options.custom.aiAgents.pi.speed = {
    default = lib.mkOption {
      # flex and ultrafast exist only for some model families, so the speed extension would reject them as defaults.
      type = lib.types.enum [
        "off"
        "fast"
      ];
      default = "fast";
      description = "Speed for interactive Pi.";
    };
    delegate = lib.mkOption {
      # --speed falls back to off for families without the requested tier.
      type = lib.types.enum [
        "off"
        "fast"
        "flex"
        "ultrafast"
      ];
      default = "off";
      description = "Default speed for pi-delegate children.";
    };
    modelFamilies = lib.mkOption {
      # Replaces the speed extension's built-in modelFamilies wholesale, so list every family.
      type = lib.types.nullOr lib.types.attrs;
      default = null;
      description = "Speed extension modelFamilies, or null for its built-in families.";
    };
  };

  options.custom.aiAgents.pi.classifier = lib.mkOption {
    type = lib.types.nullOr (lib.types.strMatching modelIdPattern);
    default = "openrouter/~typesafe/jev-latest";
    description = "Classifier recommended in Pi's AGENTS.md, or null to omit it.";
  };

  # Providers are defined in ts-utils/agent-config.ts; chai adds pi's chai-web MCP server and drops its web-search skill.
  options.custom.aiAgents.webSearchProvider = lib.mkOption {
    type = lib.types.enum [
      "kagi"
      "exa"
      "chai"
    ];
    default = "kagi";
    description = "Web search provider that agent templates and skills point at.";
  };

  options.custom.aiAgents.pi.mcp = {
    servers = lib.mkOption {
      type = lib.types.listOf (lib.types.enum (builtins.attrNames catalog));
      default = [ ];
      description = "Names of Pi MCP servers to configure on this machine.";
    };

    rendered = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      internal = true;
      description = "The Pi MCP configuration as JSON.";
    };
  };

  config = {
    home.file.".pi/agent/extension-config/preset.jsonc".text = builtins.toJSON {
      cycleShortcut = "ctrl+p";
      presets = lib.genAttrs cfg.presets renderPreset;
    };

    home.file.".pi/agent/extension-config/speed.jsonc".text = builtins.toJSON (
      {
        defaults = lib.genAttrs [ "claude-5" "gpt-6" ] (_: cfg.speed.default);
      }
      // lib.optionalAttrs (cfg.speed.modelFamilies != null) { inherit (cfg.speed) modelFamilies; }
    );

    custom.aiAgents.pi.mcp.servers = lib.mkIf (config.custom.aiAgents.webSearchProvider == "chai") [
      "chai-web"
    ];

    custom.aiAgents.pi.mcp.rendered = builtins.toJSON {
      mcpServers = lib.getAttrs cfg.mcp.servers catalog;
    };

    home.file.".pi/agent/mcp.json".text = cfg.mcp.rendered;
  };
}
