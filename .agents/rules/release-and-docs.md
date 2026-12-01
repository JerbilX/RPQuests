---
trigger: always_on
---

# Reglas de PR, Documentación y Validación (RPQuest)

1. **Sincronización de Documentación en Tareas (`feat` / `fix` / `ui` / `refactor` / Estructura):**
   - Al agregar, modificar o **eliminar** funcionalidades visibles, keybinds o módulos en `src/` / `lang/`, actualizar en el **mismo PR** los cuatro docs públicos: **`README.md`**, **`README.es.md`**, **`docs/esoui-description.bbcode`** y (si aplica) **`readme.txt`**.
   - **Cero features fantasma ni ocultas:** Al retirar una funcionalidad visible, agregar su patrón en `RETIRED_DOC_TERMS` dentro de `scripts/check-esoui.sh` para bloquear regresiones en CI.

2. **Releases `dev` -> `main` (`vX.Y.Z`):**
   - Antes de promover `dev` a `main`, seguir el checklist completo en `docs/release-checklist.md`.

3. **Formato Público, Keybinds y Títulos en Inglés:**
   - En `docs/esoui-description.bbcode`, `README.md`, `README.es.md` y `readme.txt`, **nunca incluir slash commands** (`/rpquest`, `/rpq`); documentar solo **keybinds** (`Settings -> Controls -> RPQuest`).
   - En `docs/esoui-description.bbcode`, conservar bajo el título el bloque `[SIZE="4"][COLOR="DarkRed"][B]Notice:[/B][/COLOR] ...[/SIZE]` (`SIZE="4"` o superior).
   - **Títulos de commits y PRs en inglés:** Todo `git commit` y `gh pr create` debe redactarse en **inglés** para el changelog automático de ESOUI/GitHub.

4. **Validación en Una Sola Pasada:**
   - Al cerrar los cambios del PR, ejecutar la suite completa de verificación (`luajit tests/run.lua`, `luacheck .`, `./scripts/check-esoui.sh`) una sola vez tras la edición final, evitando bucles repetidos de tests intermedios.
