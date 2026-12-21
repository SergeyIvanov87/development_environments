# Repository agent guidance

When adding a development container image, read `.agents/skills/build-container/SKILL.md`. When maintaining an existing image, also read its applicable image-specific skill; its image-specific instructions take precedence over the general skill where they differ:

- Codex IDE: `.agents/skills/maintain-codex-ide/SKILL.md`
- Cursor IDE: `.agents/skills/maintain-cursor-ide/SKILL.md`
- System development base: `.agents/skills/maintain-system-development/SKILL.md`

Adapt the guidance to the user's request and current repository conventions.

For container size changes, follow `.agents/skills/image-size-optimization/SKILL.md` alongside the applicable image guidance.
