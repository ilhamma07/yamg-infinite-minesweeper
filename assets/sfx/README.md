# Sound effects

Drop short `.wav` clips here. Missing files are ignored at runtime, so the
game works without them — add these when ready:

- `reveal.wav`    — cell / flood-fill reveal
- `flag.wav`      — place or remove a flag
- `powerup.wav`   — power-up collected / extra life saved
- `explosion.wav` — mine hit
- `gameover.wav`  — run ends

Keep them short (< 1s) and small. Referenced in
`lib/features/settings/application/feedback_provider.dart`.
