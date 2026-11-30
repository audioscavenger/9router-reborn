import { defineConfig, globalIgnores } from "eslint/config";
import nextVitals from "eslint-config-next/core-web-vitals";
import sonarjs from "eslint-plugin-sonarjs";
import unicorn from "eslint-plugin-unicorn";

// Anti-slop rules: sonarjs (cognitive complexity, duplicate strings, identical functions)
// + unicorn (prevent abbreviations, consistent naming, no-null-prefer-undefined, etc.).
const eslintConfig = defineConfig([
  ...nextVitals,
  {
    plugins: { sonarjs, unicorn },
    rules: {
      // sonarjs anti-slop
      "sonarjs/cognitive-complexity": ["warn", { maximum: 15 }],
      "sonarjs/no-duplicate-string": "warn",
      "sonarjs/no-identical-functions": "warn",
      "sonarjs/no-small-switch": "warn",
      // unicorn anti-slop (kept light to avoid noise in an existing codebase)
      "unicorn/prevent-abbreviations": "off",
      "unicorn/no-null": "off",
      "unicorn/explicit-length-check": "warn",
      "unicorn/numeric-separators-style": "warn",
    },
  },
  // Override default ignores of eslint-config-next.
  globalIgnores([
    // Default ignores of eslint-config-next:
    ".next/**",
    "out/**",
    "build/**",
    "next-env.d.ts",
  ]),
]);

export default eslintConfig;
