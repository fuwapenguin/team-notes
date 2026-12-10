import {defineConfig} from "vitest/config";

export default defineConfig({
  test: {
    globals: true,
    root: "./src",
    setupFiles: ["./__tests__/setup.ts"],
    environment: "node",
    testTimeout: 10000,
    exclude: ["__tests__/online/**", "__tests__/rules/**"],
  },
});
