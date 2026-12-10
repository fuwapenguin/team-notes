import {defineConfig} from "vitest/config";

export default defineConfig({
  test: {
    globals: true,
    root: "./src",
    environment: "node",
    testTimeout: 30000,
    setupFiles: ["./__tests__/online/setup.ts"],
    include: ["__tests__/online/**/*.test.ts"],
    fileParallelism: false,
    pool: "forks",
  },
});
