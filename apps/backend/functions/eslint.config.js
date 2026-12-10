const {defineConfig} = require("eslint/config");
const js = require("@eslint/js");
const tseslint = require("typescript-eslint");
const prettier = require("eslint-config-prettier");
const globals = require("globals");

module.exports = defineConfig(
  {
    ignores: ["lib/**", "coverage/**", "vitest.config*.ts", "scripts/**"],
  },
  js.configs.recommended,
  tseslint.configs.recommended,
  {
    files: ["**/*.ts", "**/*.js"],
    languageOptions: {
      ecmaVersion: "latest",
      sourceType: "module",
      globals: {...globals.node},
      parserOptions: {
        // tsconfig.json leaves the tests out, so type information comes from tsconfig.dev.json.
        project: ["./tsconfig.dev.json"],
        tsconfigRootDir: __dirname,
      },
    },
    rules: {
      "@typescript-eslint/no-floating-promises": ["error", {ignoreVoid: false}],
      "@typescript-eslint/no-misused-promises": "error",
      "no-duplicate-imports": ["error", {allowSeparateTypeImports: true}],
      "camelcase": ["error", {properties: "never"}],
      "guard-for-in": "error",
      "new-cap": "error",
      "no-caller": "error",
      "no-cond-assign": "off",
      "no-extend-native": "error",
      "no-extra-bind": "error",
      "no-invalid-this": "error",
      "no-multi-str": "error",
      "no-new-wrappers": "error",
      "no-object-constructor": "error",
      "no-throw-literal": "error",
      "no-var": "error",
      "no-with": "error",
      "one-var": ["error", {var: "never", let: "never", const: "never"}],
      "prefer-const": ["error", {destructuring: "all"}],
      "prefer-promise-reject-errors": "error",
      "prefer-rest-params": "error",
      "prefer-spread": "error",
    },
  },
  {
    files: ["eslint.config.js"],
    extends: [tseslint.configs.disableTypeChecked],
    languageOptions: {sourceType: "commonjs", parserOptions: {project: false}},
    rules: {"@typescript-eslint/no-require-imports": "off"},
  },
  prettier,
);
