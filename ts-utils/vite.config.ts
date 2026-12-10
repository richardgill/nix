import { defineConfig } from "vite-plus";

export default defineConfig({
  pack: {
    entry: { "build-templates.bundle": "./build-templates.ts" },
    format: "esm",
    outDir: "../flake/template-builder",
    clean: false,
    shims: true,
    outputOptions: { codeSplitting: false },
    // Nix runs the bundle without a node_modules directory.
    deps: { alwaysBundle: [/.*/], onlyBundle: false },
  },
});
