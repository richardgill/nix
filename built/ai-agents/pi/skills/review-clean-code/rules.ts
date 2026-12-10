import { posix } from "node:path";

const extensionsByLanguage = {
  ts: [".ts", ".tsx", ".mts", ".cts"],
  js: [".js", ".jsx", ".mjs", ".cjs"],
  go: [".go"],
  python: [".py"],
  rust: [".rs"],
  ruby: [".rb"],
  shell: [".sh"],
} as const;

export type Language = keyof typeof extensionsByLanguage;
export type Target = "production" | "test" | "skip";
export type Scope = "pr-diff" | "hunk" | "hunk-and-similar";
export type Overrides = Readonly<Record<string, Target>>;

export const resolveLanguage = (path: string): Language | undefined => {
  const extension = posix.extname(path).toLowerCase();
  return (Object.keys(extensionsByLanguage) as Language[]).find((language) =>
    extensionsByLanguage[language].some((suffix) => suffix === extension),
  );
};

const hasSupportedExtension = (path: string) => resolveLanguage(path) !== undefined;

// Repo overrides run first, then the first matching entry wins.
// Skip generated and vendored files before tests, and tests before production.
const targets = [
  {
    target: "skip",
    globs: [
      "**/{generated,vendor,vendored,third_party,node_modules,dist,build,__snapshots__,snapshots}/**",
      "**/*.{lock,snap}",
      "**/{package-lock.json,npm-shrinkwrap.json,pnpm-lock.yaml,bun.lockb,go.sum}",
      "**/*.{generated.*,gen.*,min.js,pb.go}",
    ],
  },
  {
    target: "test",
    globs: [
      "**/{test,tests,__tests__,e2e,spec,specs}/**",
      "**/*.{test,spec}.{ts,tsx,mts,cts,js,jsx,mjs,cjs}",
      "**/*_test.go",
      "**/{test_*,*_test}.py",
      "**/*_spec.rb",
    ],
  },
  { target: "production", match: hasSupportedExtension },
] as const;

export const parseOverrides = (json: string): Overrides => {
  const data = JSON.parse(json)?.targets;
  if (!data || typeof data !== "object" || Array.isArray(data)) throw new Error("Expected a targets object");
  for (const [path, target] of Object.entries(data)) {
    const normalized = path.replace(/\/$/, "");
    if (!normalized || posix.isAbsolute(path) || normalized.split("/").some((segment) =>
      !segment || segment === "." || segment === ".."
    ) || !["production", "test", "skip"].includes(String(target)) || typeof target !== "string") {
      throw new Error(`Invalid review target override: ${JSON.stringify([path, target])}`);
    }
  }
  return data;
};

const matchOverride = (path: string, overrides: Overrides) => {
  if (Object.hasOwn(overrides, path)) return path;
  return Object.keys(overrides)
    .filter((prefix) => prefix.endsWith("/") && path.startsWith(prefix))
    .sort((a, b) => b.length - a.length)[0];
};

const matchGlob = (path: string, glob: string) => {
  // Node's globstar skips hidden segments. Built-in patterns are not dot-prefixed.
  const visible = path.split("/").map((segment) => segment.startsWith(".") ? `_${segment}` : segment).join("/");
  return posix.matchesGlob(visible, glob);
};

export type ResolvedTarget =
  | { target: "skip"; reason: string }
  | { target: "production" | "test"; reason: string; language: Language };

export const resolveTarget = (path: string, overrides: Overrides): ResolvedTarget => {
  const override = matchOverride(path, overrides);
  const language = resolveLanguage(path);
  if (override !== undefined) {
    const target = overrides[override];
    const reason = `repo override: ${override}`;
    if (target === "skip") return { target, reason };
    if (language) return { target, reason, language };
    return { target: "skip", reason: `${reason}, but unsupported source extension` };
  }
  for (const entry of targets) {
    if (entry.target === "production" && language && entry.match(path)) {
      return { target: entry.target, reason: "supported source extension", language };
    }
    if (entry.target !== "production") {
      const glob = entry.globs.find((pattern) => matchGlob(path, pattern));
      if (glob && entry.target === "skip") return { target: "skip", reason: `path matches ${glob}` };
      if (glob && language) return { target: "test", reason: `path matches ${glob}`, language };
    }
  }
  return { target: "skip", reason: "unsupported source extension" };
};

type Rule = {
  id: string;
  target: "production" | "test" | "shared";
  scope: Scope;
  languages?: readonly Language[];
  question: string;
};

export const rules = [
  {
    id: "clean-break",
    target: "production",
    scope: "pr-diff",
    question: "Did this PR introduce an unnecessary shim, fallback, or parallel legacy path? Don't flag compatibility that was requested or is required by a known consumer. When consumer or intent is unclear, ask rather than assuming a clean break is safe.",
  },
  {
    id: "cross-file-indirection",
    target: "production",
    scope: "pr-diff",
    question: "Do the changed files add an unnecessary forwarding layer or duplicate an actual decision across boundaries? Only flag a concrete smaller design that preserves ownership and readability. Similar-looking independent logic is not duplication.",
  },
  {
    id: "main-flow",
    target: "production",
    scope: "hunk",
    question: "Does changed orchestration bury what it does under how it does it? Is there a cohesive named step that would make the flow easier to follow, or needless jumping between helpers? More than 15 lines is a cue to look, not a finding or a reason to split by itself.",
  },
  {
    id: "one-use-helper",
    target: "production",
    scope: "hunk",
    question: "Does a changed small helper add indirection to its only apparent caller without naming a meaningful idea or clarifying a boundary? A useful name, clearer orchestration, genuine reuse or a framework boundary justifies extraction. Candidate call sites aren't proof of one use; mark insufficient if a caller is essential and missing.",
  },
  {
    id: "early-guard",
    target: "production",
    scope: "hunk",
    question: "Would a changed invariant check read more clearly as an early return or throw? Don't suggest a guard that would reorder side effects.",
  },
  {
    id: "io-boundaries",
    target: "production",
    scope: "hunk",
    question: "Does changed code needlessly interleave fetching or emitting with transformation? Flag only when a concrete fetch, pure transform, emit separation would simplify the code without changing effect order, transaction semantics or error handling.",
  },
  {
    id: "argument-meaning",
    target: "production",
    scope: "hunk",
    question: "Do changed callers obscure argument meaning or order with numerous or easily swapped positional values? Prefer named object fields only when they clarify a real call site. Leave conventional positional args alone.",
  },
  {
    id: "nested-ternary",
    target: "shared",
    scope: "hunk",
    languages: ["ts", "js"],
    question: "Did the edit introduce a conditional expression nested inside another conditional expression? Compare the actual before/after expressions. Ignore strings, comments, type syntax, independent neighboring conditionals and edits to existing nesting. Suggest if/else or early returns where clearer.",
  },
  {
    id: "comments",
    target: "shared",
    scope: "hunk",
    question: "Did the change remove or needlessly restyle a pre-existing comment, or add a comment that narrates the PR or obvious code instead of explaining intent or a non-obvious failure? In TS/JS prefer // for new comments, except directive, documentation or tooling syntax that needs another form. Don't preserve misleading comments for removed behavior.",
  },
  {
    id: "spacing",
    target: "shared",
    scope: "hunk",
    question: "Does the change obscure logical steps with missing blank lines or separate closely related statements with excessive blank lines? Don't flag tiny preferences or formatter-required spacing.",
  },
  {
    id: "mutation",
    target: "shared",
    scope: "hunk",
    question: "Does newly introduced mutation make the flow harder to reason about than a simple immutable or functional form? Leave clearer mutation and required library or performance patterns alone.",
  },
  {
    id: "ts-function-style",
    target: "shared",
    scope: "hunk",
    languages: ["ts"],
    question: "Does the change introduce a function declaration instead of a const arrow, a default export without a framework or existing convention, or an avoidably nested definition? Respect syntax and callback, closure, hoisting, receiver, or library requirements; anonymous callback arguments aren't nested definitions.",
  },
  {
    id: "ts-derived-types",
    target: "shared",
    scope: "hunk",
    languages: ["ts"],
    question: "Does changed TypeScript introduce an interface where a type alias fits without breaking established conventions or needed declaration merging? Does it duplicate a type already owned by a Zod schema where z.infer would be equivalent? Don't assume inferred input and output types are interchangeable.",
  },
  {
    id: "js-operators",
    target: "shared",
    scope: "hunk",
    languages: ["ts", "js"],
    question: "Does changed TS/JS use ??=, double negation where Boolean(value) is equivalent, or || for a fallback where every non-nullish value should be retained? Don't claim || and ?? are equivalent for false, zero, NaN or empty strings.",
  },
  {
    id: "js-control-flow",
    target: "shared",
    scope: "hunk",
    languages: ["ts", "js"],
    question: "Did the change introduce while, switch, continue, break, in, or delete without a good reason? Consider whether a plainly clearer alternative preserves behavior. Ignore token lookalikes, property names, strings, and TypeScript mapped-type syntax.",
  },
  {
    id: "shell-inline-language",
    target: "shared",
    scope: "hunk",
    languages: ["shell"],
    question: "Does a changed shell script embed substantial logic in another language that would be easier to read as a separate source file? Ignore short commands and explainable exceptional cases.",
  },
  {
    id: "test-outcomes",
    target: "test",
    scope: "hunk",
    question: "Do changed cases assert useful distinct behavior, or add repetition that makes meaningful outcomes harder to see? Don't count useful similar tests as duplicates just for sharing setup. A test-only helper that has no test assertions is not itself a test case.",
  },
  {
    id: "table-tests",
    target: "test",
    scope: "hunk",
    question: "Do changed tests repeat the same setup, action, and assertion shape across inputs? Prefer a table only if it makes the distinct outcomes easier to read.",
  },
  {
    id: "test-each",
    target: "test",
    scope: "hunk",
    languages: ["ts", "js"],
    question: "Does a newly introduced it.each or test.each obscure the case table compared with a named testCases.each supported by this repo? Don't invent such a helper if the visible framework or prior code doesn't support it.",
  },
  {
    id: "test-convention",
    target: "test",
    scope: "hunk-and-similar",
    question: "Does the change depart from a consistent convention in comparable base-branch tests? Compare the same test level and test cases with cases, helpers with helpers. If peers disagree or aren't demonstrably comparable, mark context insufficient.",
  },
  {
    id: "production-convention",
    target: "production",
    scope: "hunk-and-similar",
    question: "Does the change depart from a concrete and consistent convention among base-branch files with the same responsibility? Compare role before proximity. Don't infer a convention from conflicting examples, unrelated roles, or a single peer.",
  },
] as const satisfies readonly Rule[];

export const applies = (rule: Rule, source: { target: "production" | "test"; language: Language }): boolean =>
  (rule.target === "shared" || rule.target === source.target)
  && (rule.languages?.includes(source.language) ?? true);

export const jevQuestions = (batch: readonly Rule[]) => Object.fromEntries(
  batch.map(({ id, target, languages, question }) => [id, {
    type: "choice" as const,
    instructions: `Judge only changed ${target === "shared" ? "production or test" : target} lines${languages ? ` in ${languages.join("/")}` : ""}; other code is evidence only. ${question}`,
    criteria: {
      candidate: "A concrete issue introduced or made materially worse by the change, with a changed-line anchor. Verify before reporting.",
      none: "No actionable newly introduced issue in the supplied change.",
      insufficient: "A material judgment needs missing before, after, caller, peer, or intent evidence.",
    },
  }]),
);
