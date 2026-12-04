## ADDED Requirements

### Requirement: Editable content and portable packages
The runtime SHALL use the pinned `stbange/engine` with C11, SDL3, OpenGL and Emscripten WebGL2. Lua 5.1 scripts, scenes, graphics and sound SHALL ship as external files. First-party code SHALL use MIT and Massive art and audio SHALL use CC BY 4.0 with credits.

#### Scenario: Edit an encounter
- **WHEN** a player edits an enemy definition and reloads a compatible package
- **THEN** the runtime reads the changed game files with the existing executable or WebAssembly binary

### Requirement: Tested main branch releases
The release workflow SHALL validate OpenSpec, require at least 95 percent executable-line unit coverage for first-party Lua and C independently, and run automated engine playtests. Windows, Linux, macOS and Web SHALL be built from `main`, and Pages SHALL publish a successful web artifact referred to at the top of the README.

#### Scenario: A main build passes
- **WHEN** the release checks pass with Pages enabled
- **THEN** Actions deploys the game at the repository Pages URL and verifies its manifest and WebAssembly delivery
