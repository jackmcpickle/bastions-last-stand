# Bastion’s Last Stand

- Run commands from the repository root. Use the mise lock and the single Python environment in `balance_ai/.venv`. Use `uv run --project balance_ai --locked` for Python tools.
- Run `mise exec -- scripts/verify lint` after edits. Run `mise exec -- scripts/verify all` before handing off. The individual CI commands and setup are in CONTRIBUTING.md.
- Keep gameplay decisions in `simulation/` and feedback in `ui/` or `visuals/`. Add a deterministic regression test for behavior changes. Never use a real API key or player save in tests.
- Regenerate art and audio from the scripts listed in docs/demo.md. Include generated assets with their source. Never commit local tool installs, virtual environments or the Godot cache.
- Use conventional commit subjects. Keep mechanical formatting separate from behavior changes.
