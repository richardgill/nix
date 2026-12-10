export type ModelFamily = "anthropic" | "openai" | "google";

export type WebSearchProvider = {
  id: string;
  displayName: string;
  // Skill wrapping the provider's CLI, or null when the agent gets a native search tool instead.
  skill: string | null;
  searchCommand: string;
  fetchCommand: string;
  focusedFetchCommand: string;
  quickAnswerCommand: string;
  prerequisites: readonly string[];
};

export type AgentConfig = {
  sharedSkills: boolean;
  excludeSkills?: readonly string[];
  builtInWebSearch: boolean;
  webSearchName: string;
  webFetchName: string;
  webSearchProvider: WebSearchProvider;
  sharedAgents: boolean;
  commands: boolean;
  commandsFolder: string;
  binary: string;
  modelFamily: ModelFamily;
};

const webSearchSkill = "web-search";

const kagi = {
  id: "kagi",
  displayName: "Kagi",
  skill: webSearchSkill,
  searchCommand: 'kagi search "<query>"',
  // Only session-token features: ask-page needs an extra Assistant cookie, and extract needs Extract API access.
  fetchCommand: "kagi summarize --subscriber --url <url>",
  focusedFetchCommand:
    "kagi summarize --subscriber --summary-type keypoints --url <url>",
  quickAnswerCommand: 'kagi quick "<question>"',
  prerequisites: [
    "`kagi` must be installed and available in PATH.",
    "Credentials come from the environment (`KAGI_SESSION_TOKEN`); check them with `kagi auth status`.",
  ],
} as const satisfies WebSearchProvider;

export const webSearchProviders = {
  exa: {
    id: "exa",
    displayName: "Exa",
    skill: webSearchSkill,
    searchCommand: 'exa-search.js "<query>"',
    fetchCommand: "exa-contents.js <url> --text",
    focusedFetchCommand: 'exa-contents.js <url> --highlights "<query>"',
    quickAnswerCommand: 'exa-search.js "<question>" --num 5',
    prerequisites: [
      "`exa-search.js`, `exa-contents.js`, and `exa-similar.js` must be available in PATH.",
      "The Exa API key must be configured.",
    ],
  },
  kagi,
  // CH inference gateway search through pi's chai-web MCP tool; the gateway can't fetch pages, so Kagi still fetches.
  chai: { ...kagi, id: "chai", displayName: "the web_search tool", skill: null },
} as const satisfies Record<string, WebSearchProvider>;

export type WebSearchProviderId = keyof typeof webSearchProviders;

export const getAgents = (provider: WebSearchProvider) => {
  // Only pi has the chai-web tool, so other agents that search through a CLI keep Kagi.
  const cliProvider = provider.skill ? provider : webSearchProviders.kagi;

  return {
    claude: {
      sharedSkills: true,
      excludeSkills: [webSearchSkill],
      builtInWebSearch: true,
      webSearchName: "WebSearch",
      webFetchName: "WebFetch",
      webSearchProvider: cliProvider,
      sharedAgents: true,
      commands: true,
      commandsFolder: "commands",
      binary: "cl",
      modelFamily: "anthropic",
    },
    codex: {
      sharedSkills: true,
      builtInWebSearch: false,
      webSearchName: cliProvider.displayName,
      webFetchName: cliProvider.fetchCommand,
      webSearchProvider: cliProvider,
      sharedAgents: false,
      commands: true,
      commandsFolder: "commands",
      binary: "codex",
      modelFamily: "openai",
    },
    ampcode: {
      sharedSkills: true,
      builtInWebSearch: false,
      webSearchName: cliProvider.displayName,
      webFetchName: cliProvider.fetchCommand,
      webSearchProvider: cliProvider,
      sharedAgents: false,
      commands: true,
      commandsFolder: "commands",
      binary: "amp",
      modelFamily: "openai",
    },
    opencode: {
      sharedSkills: true,
      excludeSkills: [webSearchSkill],
      builtInWebSearch: true,
      webSearchName: "kagi",
      webFetchName: "webfetch",
      webSearchProvider: cliProvider,
      sharedAgents: false,
      commands: true,
      commandsFolder: "command",
      binary: "oc",
      modelFamily: "anthropic",
    },
    pi: {
      sharedSkills: true,
      excludeSkills: [
        "diff",
        "pr-diff",
        "worktrees",
        ...(provider.skill ? [] : [webSearchSkill]),
      ],
      builtInWebSearch: false,
      webSearchName: provider.displayName,
      webFetchName: provider.fetchCommand,
      webSearchProvider: provider,
      sharedAgents: false,
      commands: false,
      commandsFolder: "",
      binary: "pi",
      modelFamily: "openai",
    },
  } as const satisfies Record<string, AgentConfig>;
};

export type AgentName = keyof ReturnType<typeof getAgents>;
