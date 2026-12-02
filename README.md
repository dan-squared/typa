# <img src="Resources/typa%20logo.png" width="48" align="center" /> Typa

Typa is a native macOS typing trainer built for calm, focused practice. Instead of throwing random words at you or chasing flashy speed-test leaderboards, it learns which keys and letter combinations slow you down and builds lessons around them, while keeping all of your data on your Mac.

## Features

- **Adaptive Learning & Test Modes**: Switch between guided `Learning` lessons that evolve with your typing and `Test` runs for Common Words, Code Words, Numbers, or Custom Text.
- **100% Local & Private**: Your sessions, settings, and progress never leave your Mac. No accounts, no cloud sync, no tracking.
- **Native macOS Craft**: Built with SwiftUI for a quiet, responsive desktop feel with customizable typography, caret styles, subtle background texture, and optional mechanical key sound packs (`Alpaca`, `Apex Pro`).
- **Clear Progress Dashboard**: View your WPM and accuracy trends, daily goal and streak activity, recent sessions, and an interactive QWERTY Key Mastery map showing speed, accuracy, stability, and slowest letter pairs.

## How Adaptive Learning Works

Every lesson in `Learning` mode is shaped by how you actually type:

- **Pause-Proof Speed Tracking**: Mid-session breaks or distractions are filtered out so a single pause never skews your key speeds.
- **Spots Hesitation, Not Just Slowness**: Typa notices when a key is inconsistent or forces you to hesitate, not only when its average speed is low.
- **Forgiving Recent Accuracy**: Recent clean sessions outweigh early mistakes, so a rough start never permanently holds a key back.
- **Spaced Review**: Keys you have already mastered are gently brought back into practice before muscle memory fades.
- **Ergonomic Pair Awareness**: Letter pairs are judged against what is physically natural on a QWERTY keyboard (alternating hands vs. same-finger stretches), alongside pairs where you frequently slip or backspace.
- **Never Traps You on One Key**: If a single stubborn key plateaus while the rest of your active keys are solid, Typa keeps practicing it without locking the rest of the alphabet.
- **Balanced Lesson Flow**: Each lesson blends targeted bottleneck drills (~50%), spaced review (~30%), and natural high-frequency words (~20%) so practice stays effective and pleasant to type.

### Under the Hood (Engine v2)

- **20% Trimmed Mean / Median Latency**: Per-key and per-bigram intervals are trimmed per session (median when `< 5` samples) to eliminate pause outliers.
- **Log-Normal Latency & Hesitation Variance**: Tracks mean and variance in log-space per key to model consistency alongside raw speed.
- **Recency-Weighted Beta-Binomial Accuracy**: Applies a `0.90` per-session decay to prior hits/misses so recent mastery outweighs early mistakes.
- **FSRS Spaced Review**: Models per-key memory stability $S$ and retrievability $R(t) = (1 + t / 9S)^{-1}$ to schedule review before forgetting.
- **Biomechanically Normalized Bigrams & Telemetry**: Normalizes QWERTY transitions by ergonomic baseline (`1.00×` alternating hands, `1.06×` inward roll, `1.15×` double letter, `1.42×–1.52×` same-finger / row jump) and folds in missed digraphs and correction hotspots.
- **Soft Frontier Unlock & ZPD Pacing**: Unlocks new keys when `>= 85%` of active keys are mastered and a single lagging key has plateaued, while shifting target word length by recent accuracy.
- **Bitmask-Indexed (`UInt32`) 50/30/20 Composer**: Filters the corpus via bitwise letter masks and scores candidates by information gain per keystroke with 3-character prefix spacing.

## Installing on macOS

Typa is intentionally distributed unsigned.

- **Requirements**: macOS 26.2+ on Apple Silicon

After dragging `Typa.app` from the DMG into `/Applications`:
1. Clear the quarantine flag in Terminal:
   ```bash
   xattr -cr /Applications/Typa.app
   ```
2. Or open `Typa.app`, click **Done** on the Gatekeeper prompt, then go to **System Settings -> Privacy & Security** and click **Open Anyway**.

## Credits & Inspiration

Typa stands on the shoulders of giants. This project is built with deep appreciation for:

- **Keybr**: For the foundational philosophy of adaptive, algorithmic typing practice.
- **Protypist**: For proving that a typing tool can be a premium, beautiful macOS citizen.
