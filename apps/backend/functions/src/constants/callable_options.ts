// The app ships no App Check provider yet; turning enforcement on is a launch gate.
export const CALLABLE_OPTS = {
  enforceAppCheck: false,
} as const;
