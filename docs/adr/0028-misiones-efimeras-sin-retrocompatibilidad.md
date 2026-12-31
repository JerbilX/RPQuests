---
status: accepted
date: 2026-12-31
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0013-protocolo-versionado-de-esquema-y-migraciones-de-misiones.md
  - docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
---

# 0028 - Misiones Efímeras sin Retrocompatibilidad Durante Desarrollo

## Contexto y Planteamiento del Problema
RPQuest se encuentra en etapa activa de desarrollo. Sostener retrocompatibilidad estricta con misiones creadas o enviadas en versiones anteriores obliga a mantener migraciones, ramas defensivas de lectura en `ShareCodec` / `QuestMigration` y límites artificiales de diseño o UX pensados para no romper contratos antiguos.

## Impulsores de la Decisión (Decision Drivers)
* **Agilidad de Desarrollo y UX:** Priorizar un diseño simple, limpio y sin restricciones heredadas por formatos o topes antiguos.
* **Naturaleza Efímera de las Misiones:** Las misiones en RPQuest se crean, juegan y descartan; no constituyen datos persistentes de largo plazo que deban sobrevivir entre versiones del addon durante la fase de desarrollo.
* **Cero Sobreingeniería:** Evitar complejidad innecesaria en migraciones, *clamps* de compatibilidad o wrappers pensados para clientes desactualizados.

## Decisión Adoptada
1. **Sin Retrocompatibilidad Obligatoria para Misiones:** Durante el desarrollo del addon no se exige compatibilidad hacia atrás con misiones guardadas o recibidas bajo esquemas o codecs `RPQ*` anteriores.
2. **Permiso Explícito para Simplificar:** Al evolucionar estructuras de misión, codecs (`ShareCodec`), límites de entidades o flujos de UI, se pueden reemplazar contratos anteriores sin agregar capas de migración ni preservar límites heredados solo por compatibilidad.
3. **Referencia en Políticas de Proyecto:** Esta decisión queda reforzada como regla de repositorio en `.agents/rules/ephemeral-quests.md` para todas las sesiones e implementaciones futuras.

## Consecuencias
* **Positivas:**
  * Código más pequeño y mantenible en `ShareCodec`, `QuestRepository` y UI.
  * Mayor libertad para iterar sobre UX, esquemas y límites (por ejemplo, eliminar topes rígidos como `DIALOGUE.MAX_NPCS` cuando el presupuesto dinámico de correo ya protege el transporte).
* **Negativas / Trade-offs:**
  * Las misiones creadas con versiones anteriores pueden invalidarse o truncarse tras cambios de formato durante el desarrollo. Esto es aceptado explícitamente por el Arquitecto.
