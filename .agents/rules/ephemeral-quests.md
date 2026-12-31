# Ephemeral Quests (No Backward Compatibility)

- **Architectural rule ([ADR-0028](../../docs/adr/0028-misiones-efimeras-sin-retrocompatibilidad.md)):** RPQuest quests are considered **ephemeral** during active development.
- Do **not** constrain schema design, codecs (`ShareCodec`), entity limits, or UI/UX to preserve backward compatibility with quests created or sent in older addon versions.
- Do **not** add speculative migration shims or legacy compatibility clamps unless explicitly requested for a specific task.
- Prefer the simplest, cleanest current contract over supporting superseded quest formats.
