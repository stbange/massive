# Massive

Use `main` for project changes and GitHub Actions for Pages. Use OpenSpec for changes and follow the Ponytail skill in `.agents/skills/ponytail`.

## Engine (`stbange/engine`)

- Engine checkout lives in `engine/`. Keep its checkout pinned and unmodified. Apply Massive's projection and renderer bindings to the prepared build copy.
- Before editing game code, read `engine/.agents/skills/engine-gamedev/SKILL.md`, `engine/lua/eng_api.lua`, and `engine/assets/shared/catalog.json`.
- Use right-handed coordinates (`+X` right, `+Y` up, `-Z` forward, `1.0 = 1m`), strict Lua 5.1 with `bit.*`, and seeded engine RNG.
- Verify milestones with `python3 engine/.agents/skills/engine-conformity-check/scripts/check_conformity.py --strict game`, the runner's `--headless --doctor --fuzz-seeds 3 --game game`, and `--headless --game game --test tests/playtest.lua --seed 42 --max-frames 300`. Pass `--repo-root engine` to the runner.
- Follow `engine/.agents/skills/engine-upgrade/SKILL.md` when updating the engine from its `main`.
