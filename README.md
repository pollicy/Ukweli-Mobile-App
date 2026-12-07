# Ukweli

Ukweli is an offline-first voice and chat ally for women in Uganda, built by Pollicy. It holds three equal pillars of community knowledge side by side — **Ugandan statutory law in plain language**, **customary practice as women live it**, and **anonymised stories from women who have been there** — alongside a multilingual community lexicon and verified Ugandan referral contacts.

## Core Architecture

- **Offline Knowledge Base & Local RAG** (`lib/data/services/local_kb_database.dart`, `lib/data/repositories/knowledge_repository.dart`): SQLite + FTS5 database pre-seeded from `assets/kb/ukweli_seed_kb.json`, with lexicon query expansion and 3-pillar balanced retrieval.
- **Offline Gemma 3 via LiteRT-LM** (`lib/data/services/gemma_llm_service.dart`): Powered by `flutter_edge_ai` + `flutter_edge_ai_litertlm` (`Gemma 3 1B` 4-bit and ultra-light `Gemma 3 270M` for low-storage Android phones). When Gemma weights are not yet downloaded, Ukweli immediately serves grounded offline RAG answers.
- **Bundled `tiny-voca` English TTS** (`lib/data/services/tiny_voca_tts_service.dart`, `lib/data/services/dizione_phonemizer.dart`): Runs `n4ze3m/tiny-voca` (`assets/tts/model.onnx`, 4.5M params, 24 kHz mono, Apache-2.0) completely offline via `flutter_onnxruntime`, paired with a pure-Dart `dizione` phonemizer front-end with Ugandan pronunciation overrides.
- **Offline English Speech-to-Text** (`lib/data/services/offline_stt_service.dart`): Pluggable `SpeechToTextService` implemented with `sherpa_onnx` (Whisper Tiny ONNX) so future Sunbird AI Luganda, Acholi, and Runyankore models can be added cleanly.
- **Safety by Default**: Zero accounts, zero cloud inference, ephemeral in-memory conversations, and a persistent **Quick Exit** button that immediately clears the session and halts audio.

## Public GitHub Knowledge Base Sync Format

Ukweli periodically checks (every 7 days when online, never auto-downloading without user consent) a public GitHub repository you configure in the **Offline** tab. You can enter either `https://github.com/<owner>/<repo>` or a direct `raw.githubusercontent.com` URL to `manifest.json`.

### 1. `manifest.json` (root of `main` branch)

```json
{
  "latest_version": 2,
  "min_schema_version": 1,
  "published_at": "2026-12-15T00:00:00Z",
  "pack_url": "packs/ukweli_kb_v2.json",
  "sha256": "<optional lowercase sha256 hex of ukweli_kb_v2.json>",
  "size_bytes": 48200,
  "release_notes": "Added Acholi land mediation guidance and updated Gulu legal aid hours."
}
```

### 2. `packs/ukweli_kb_v2.json`

Matches the exact structure of `assets/kb/ukweli_seed_kb.json` (`pack_version`, `schema_version`, `chunks`, `lexicon`, `referrals`). To honour ongoing survivor consent, set `"deleted": true` on any chunk, lexicon entry, or referral ID to remove it from users' local SQLite databases on their next update.
