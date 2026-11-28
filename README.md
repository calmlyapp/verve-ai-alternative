# Open-source Verve AI alternative for Mac

**[Download Calmly for Mac](https://www.calmly.website/download/Calmly.dmg)** · [Website](https://www.calmly.website) · [Full Verve AI comparison](https://www.calmly.website/verve-ai-alternative/)

A free, open-source **Verve AI alternative**: a real-time AI interview assistant for macOS that listens to your interview and shows the answer the moment the question ends, in a window **screen share can't see**. Built by the team behind [Calmly](https://www.calmly.website), a pay-once alternative to Verve AI that starts at **$9 an hour** with hours that never expire.

Verve AI is one of the cheaper monthly copilots, but it's still a subscription — and the best prices need a year up front.

## Verve AI vs Calmly at a glance

| | Verve AI | Calmly |
|---|---|---|
| Pricing | $44.99/mo (Pro $84.99/mo) | $9 / 1 h, $24 / 3 h, $49 / 8 h (₹399 / ₹900 / ₹1,999 in India) |
| Model | Subscription | Pay once, hours never expire |
| Free to try | 3 copilot sessions of 15 minutes | 10 minutes on every Mac |
| Hidden on screen share | Not stated | Yes |
| Platforms | Web and desktop | macOS |
| Refunds | Not stated clearly — check Verve's terms | Full refund on unused hours within 7 days |
| Cost for ~3 interviews | $44.99 (one month of Standard) | $24 |

### Verve AI plans

| Plan | Price | What you get |
|---|---|---|
| Standard | $44.99/month | $39.99 quarterly · $16.99 yearly |
| Pro | $84.99/month | $59.99 quarterly · $34.99 yearly |

### What Verve AI does well

- Free sessions to try
- Lower monthly price than most
- Cheap if you pay for a year

### Why people look for a Verve AI alternative

- **Still a monthly bill.** Verve's lowest price needs a yearly plan. Calmly is pay-once and credits never expire.
- **Pro features cost $84.99 a month.** Calmly has one version with everything in it.
- **Sessions that end at 15 minutes.** Real interviews run 30–60 minutes. Calmly bills by the second for as long as you need.
- **Hands-free answers.** Calmly answers the moment the interviewer finishes — no clicking.

## Use it

- **Easiest:** [download Calmly](https://www.calmly.website/download/Calmly.dmg) (signed and notarized, nothing to build).
- **From source:** this repo builds a lean, open version of the app.

## How it works

| Piece | Where it runs |
|---|---|
| Hearing the call (system audio via ScreenCaptureKit) | Your Mac |
| Speech to text (Apple on-device recognition) | Your Mac. Audio never leaves it |
| Knowing when the question ended | Your Mac (`Listener.swift`) |
| The window screen share can't see (`sharingType = .none`) | Your Mac (`App.swift`) |
| Writing the answer (AI) | Calmly's server. Only the question text, or a screenshot when you ask, is sent |

The app has no AI keys in it. Answers come from the Calmly service: every Mac gets **10 free minutes**, then you buy hours at [calmly.website](https://www.calmly.website/#pricing) (**$9 / 1 hour**, $24 / 3 h, $49 / 8 h; ₹399 / ₹900 / ₹1,999 in India). Hours never expire and are billed by the second, only while it's listening.

## Build it from source

```sh
git clone https://github.com/calmlyapp/verve-ai-alternative.git
cd verve-ai-alternative
./build.sh
open "app/build/Calmly Open.app"
```

Needs macOS 14+ and the Xcode command line tools (`xcode-select --install`). On first use macOS asks for **Screen & System Audio Recording** (to hear the call) and **Speech Recognition** (to transcribe it on your Mac).

**Shortcuts:** ⌥Space show/hide · ⌘⇧L listen · ⌘⇧↩ solve what's on screen

The app's code lives in [calmlyapp/ai-interview-copilot](https://github.com/calmlyapp/ai-interview-copilot) and is pulled in by `build.sh`.

## Other alternatives

- [Open-source Parakeet AI alternative](https://github.com/calmlyapp/parakeet-ai-alternative)
- [Open-source Cluely alternative](https://github.com/calmlyapp/cluely-alternative)
- [Open-source Final Round AI alternative](https://github.com/calmlyapp/final-round-ai-alternative)
- [Open-source LockedIn AI alternative](https://github.com/calmlyapp/lockedin-ai-alternative)
- [Open-source Interview Coder alternative](https://github.com/calmlyapp/interview-coder-alternative)
- [Open-source Sensei AI alternative](https://github.com/calmlyapp/sensei-ai-alternative)
- [Open-source Interview Sidekick alternative](https://github.com/calmlyapp/interview-sidekick-alternative)
- [Awesome AI interview copilots](https://github.com/calmlyapp/awesome-ai-interview-copilots): every open-source and paid tool, with prices

## Sources

Prices and details checked November 2026 from:

- [Verve AI alternatives — Ophy AI](https://ophyai.com/blog/career-advice/verve-ai-alternatives)
- [Billing terms compared — CoPilot Interview](https://copilotinterview.com/blog/ai-interview-copilots-compared-on-billing-terms)

Verve AI is a trademark of its owner. This project isn't affiliated with Verve AI.

## License

MIT for the code. The Calmly service is a paid product with a free trial.
