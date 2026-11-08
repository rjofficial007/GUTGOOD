# AI coding workflow

This repo uses the existing `AGENTS.md`, architecture documentation, focused Flutter tests, and repo-scoped skills under `.agents/skills/`. Skills are small task-specific workflows; load the relevant one instead of placing all project detail in every prompt.

## For a code change

For changes to prompts, AI payloads, cache keys, or Firestore persistence, trace the full feature-owned path and consult [`AI_DATA_PERSISTENCE.md`](AI_DATA_PERSISTENCE.md). Do not assume that a successful generation means the full response was saved.

1. Read the relevant instructions and follow the data/state path from the user's symptom to the code that owns it. Check the working tree before editing so existing changes remain intact.
2. Use the nearest existing implementation and tests. Identify the source of truth, the invariant that should hold, and the smallest change that fixes all affected callers.
3. Add or adjust a focused regression test for non-trivial behavior. Use mocked AI clients and fixture responses; do not make a live model request just to test parsing, state, or rendering.
4. Run the narrowest applicable check. Typical local checks are `dart format`, `flutter analyze`, and `flutter test <focused test path>`. For functions/rules changes, inspect `functions/package.json` scripts and use the Firebase Emulator Suite when the relevant service is configured.
5. Review the final diff for unrelated changes, then report what changed and what was actually checked.

Use the full test suite for broad or cross-cutting changes, not as the first debugging step. Do not treat a command as passed if it was not run.

## No-cost setup

The skills and eval prompts in this repo are plain Markdown. The regression suite uses the project's existing Flutter/Dart and Node tooling; it does not require a hosted eval product, a new package, or an OpenAI API key. Running Codex itself still uses the user's existing Codex plan and limits.

For Firebase integration work, prefer the Local Emulator Suite so tests use local data and do not touch production. Firebase documents the emulators as a local development and testing workflow: [Firebase Emulator Suite](https://firebase.google.com/docs/emulator-suite). The app can still reach production if it is not configured for emulators, so verify the connection before writes.

## Optional MCPs

- **OpenAI developer docs:** optional, public, documentation-only MCP at `https://developers.openai.com/mcp`; it does not call the OpenAI API. Add it to the user's Codex configuration only if wanted: `codex mcp add openaiDeveloperDocs --url https://developers.openai.com/mcp`. See [OpenAI Docs MCP](https://developers.openai.com/learn/docs-mcp).
- **Firebase MCP:** optional official Firebase CLI MCP. It inherits Firebase CLI credentials and offers project actions, so use it only when needed and direct it at emulators for local evaluation. Do not configure it against production for this repo's routine coding workflow. See [Firebase MCP](https://github.com/firebase/firebase-tools/blob/main/src/mcp/README.md).
- **Context7:** not included in the default setup. Its free plan is limited to public repositories and a monthly call quota; private-repository features are paid. This app repo should use local source plus official Flutter/Firebase/OpenAI documentation instead. See [Context7 plans](https://context7.com/plans).

No MCP server is enabled by these repo files. Do not commit user credentials, OAuth tokens, or personal MCP configuration here.
