# Extension AI

Raycast extensions call `AI.ask`, `useAI`, `AI.experimental_decide` and `environment.canAccess(AI)`
against the reader's own Settings → AI routes. The switch, per-extension answers and model live in
Settings → Extensions → AI; code is in `Features/ExtensionAI/`, with the JS API in
`Scripts/raycast-runtime/src/api/ai.js`.

## Invariants

- **Off until asked, three times over.** Settings → Extensions → AI → **Allow extensions to use AI**
  (`extensionsAIEnabled`, off by default), AI itself (`aiEnabled`), and each extension's own answer
  to a one-time dialog on its first `AI.ask`. Only a chosen Allow or Don't Allow is stored; a dialog
  dismissed, answered Not Now or not shown records nothing and asks again next time. The switches,
  model and answers stay local: none rides a backup or `settings.json`.
- **Only a gesture the user made may ask.** A command the user opened acts for them throughout. A
  background refresh does not, and neither does anything it launches through `launchCommand` or a
  `raycast://` link; the session keeps that origin, so `canAccess(AI)` is false and `AI.ask` refuses
  before any dialog. A menu-bar command acts for the user only while an item's action is running;
  its render never does, because a refresh runs the same render. The gate checks
  `ExtensionHostContext.isActingForUser` through `ExtensionHostBridge`.
- **Prompt bounds.** An empty or whitespace-only prompt and one over 256 KB are refused before any
  route is built. The prompt is the whole turn: no preamble, tools, history or web search.
- **The extension model answers unless told otherwise.** With **Use the model an extension asks
  for** (`extensionsAIHonorsModels`) off, every `AI.Model` value is answered by the pick in
  Settings → Extensions → AI, or by AI Chat's default when that pick is empty. On, a named vendor's
  model maps to the closest offered model of that vendor among enabled API connections; a host
  serving other vendors' models (`Groq_`, `Vercel_`, `gateway-`) names none, and a CLI route is
  never chosen. No match means the extension model answers.
- **Creativity is an optional temperature.** Raycast's named levels map to OpenAI's 0–2 scale; a
  number clamps to 0–2; Gemini keeps its own default. A route that refuses temperature before any
  text arrives is asked once more without it.
- **A per-extension limit.** Each extension gets 10 requests a minute and 100 an hour, counted in
  memory after consent and routing; a call that fails before any text is refunded, and a relaunch
  starts the windows fresh.
- **Every answer ends.** Leaving the command cancels the host call and any open consent dialog
  through the runtime's task cancellation, and an abort rejects with `AbortError`. No prompt or answer is logged, stored or
  shown in AI Chat; only tokens and cost a route reports join the existing usage accounting.
- **The upstream touch is a seam.** `ExtensionHostBridge` routes `ai.ask` through
  `ExtensionAIHost`; `ExtensionAIGate` owns the gates, consent and route; `ExtensionAIBridge` was
  replaced by that seam. The runtime keeps its single streaming host call and
  `AI.experimental_decide` runs on top of `AI.ask`.

## `AI.experimental_decide`

No route returns logprobs, so one prompt at creativity 0 asks the model to state a probability for
each `noul`, each option of a `choice` and each level of a `score`. The reply's first `{` to last
`}` is parsed back; `noul` is held to 0–1, `choice` normalises probabilities over options and
`score` over levels with the expected level as `score`. Malformed questions reject with `TypeError`
before any host call, and an aborted signal rejects with the signal's reason.

## Layout

| File | Holds |
| ---- | ----- |
| `Model/ExtensionAIPolicy.swift` | Pure access gates, prompt bounds, request, creativity/temperature and dangling-route rules |
| `Model/ExtensionAIRefusal.swift` | Refusal reasons and their localized messages |
| `Model/ExtensionAIRateLimit.swift` | The per-extension sliding minute and hour window |
| `Model/ExtensionAIModelRoute.swift` | Vendor and closest-model matching for a named extension model |
| `Settings/ExtensionAISettingsStore.swift` | The switches, pick, grants and defaults persistence |
| `Settings/ExtensionAISettingsSection.swift` | Settings → Extensions → AI |
| `Service/ExtensionAIHost.swift` | The seam `ExtensionHostBridge` calls |
| `Service/ExtensionAIGate.swift` | Gates, consent, routing, rate limit and streaming |
| `UI/ExtensionAICoordinator.swift` | App wiring, consent dialog and Settings actions |
| `Scripts/raycast-runtime/src/api/ai.js` | `AI.ask`, `AI.experimental_decide`, `AI.Model`, `environment.canAccess(AI)` |

Selected Redcast commits (`11c23ca5`, `dcce7c09`, `9a221c99`, `975ecda4`, `01831ac4`) supplied the
policy, consent, model route and `experimental_decide` design; this port keeps Larchcast's existing
single-call streaming bridge instead of Redcast's pull protocol. Credits are in
[PROVENANCE.md](../PROVENANCE.md).
