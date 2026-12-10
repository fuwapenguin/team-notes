import {defineConfig} from "vitest/config";

// Firestore security rules tests against the Firestore emulator; run through `npm run test:rules:emul`.
export default defineConfig({
  test: {
    globals: true,
    root: "./src",
    environment: "node",
    testTimeout: 30000,
    include: ["__tests__/rules/**/*.test.ts"],
    fileParallelism: false,
    pool: "forks",
  },
});
