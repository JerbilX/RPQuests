---
status: accepted
date: 2026-12-09
decision-makers: [JerbilX, Antigravity]
supersedes: []
superseded-by: []
amends:
  - docs/adr/0018-ejes-de-victoria-modo-freeform-y-objetivos-requeridos.md
---

# 0025 - Regla Unificada de Completado Obligatorio y Eliminación del Fallo por Objetivos Omitidos

## Contexto y Planteamiento del Problema
`ADR-0018` introdujo `required` en `discoveries[i]` y `dialogues[i]`, manteniendo la regla previa de `targets` opcionales (donde completar los targets obligatorios habilitaba el botón manual **Complete Quest** mientras quedaran targets opcionales pendientes) y evaluando los objetivos requeridos omitidos como condición de fallo (`FindMissedRequiredObjective`) al resolver el cierre de la misión.

En la práctica, esa semántica generaba dos fricciones de diseño y UX:
1. **Asimetría entre ejes y bloqueo innecesario de cierre:** Una misión con objetivos obligatorios en `targets`, `discoveries` o `dialogues` no se autocompletaba al cumplir todo lo obligatorio si quedaba algún target opcional pendiente, forzando al jugador a pulsar **Complete Quest** manualmente o a completar opcionales.
2. **Fallo punitivo por objetivos requeridos pendientes:** Si un jugador completaba los targets o descubrimientos antes de hablar con un NPC marcado `required = true` o de visitar un punto `required = true`, la misión fallaba inmediatamente (`ResolveQuestCompletion` -> `FinalizeFailedQuest`) en lugar de esperar a que el jugador cumpliera esos objetivos obligatorios.

## Impulsores de la Decisión (Decision Drivers)
* **Regla Única y Predecible:** Unificar la condición de autocompletado a través de los 3 ejes (`targets`, `discoveries`, `dialogues`) según si la misión define o no objetivos obligatorios.
* **Completado Manual Exclusivo para Free-Form (`0/0/0`):** Evitar botones de cierre manual en misiones con objetivos definidos; toda misión con al menos un objetivo se resuelve automáticamente al cumplir la regla correspondiente.
* **Semántica de Fallo Clara:** Reservar el estado `failed` para infracciones activas en runtime (`stealthMode == "required"`, `target.locationRequired == true` y abandono cooperativo en `CoopTracker`), y no para objetivos requeridos que simplemente aún no se han cumplido.

## Opciones Consideradas
* **Opción 1: Mantener `FindMissedRequiredObjective` solo para misiones con botón manual y autocompletar el resto.**
  * *Pro:* Mínimo cambio respecto a `ADR-0018`.
  * *Contra:* Mantiene la asimetría entre `targets` opcionales (botón manual) y `discoveries`/`dialogues` opcionales (autocompletado), y sigue fallando misiones si el orden de ejecución difiere del esperado.
* **Opción 2: Regla unificada de autocompletado por obligatoriedad en los 3 ejes + `CanManuallyCompleteQuest` restringido a `0/0/0` + eliminación de `FindMissedRequiredObjective` (Elegida).**
  * *Pro:* Elimina estados ambiguos, unifica los 3 ejes bajo una sola regla booleana determinista, simplifica `QuestLifecycle` y evita fallos accidentales por orden de ejecución.
  * *Contra:* En misiones con objetivos obligatorios y opcionales (como Showcase III), los opcionales deben cumplirse antes del último objetivo obligatorio para contar como bonus, ya que la misión se cierra automáticamente al cumplir todos los obligatorios.

## Decisión Adoptada
Opción elegida: **"Opción 2: Regla unificada de autocompletado por obligatoriedad en los 3 ejes + `CanManuallyCompleteQuest` restringido a `0/0/0` + eliminación de `FindMissedRequiredObjective`"**, enmendando `ADR-0018` en los puntos 1 y 2:

1. **Regla Unificada de Autocompletado (`QuestLifecycle:AreAllObjectivesCompleted`):**
   * **Misión `0/0/0` (Free-Form puro):** Nunca se autocompleta (`false`).
   * **Con al menos un objetivo obligatorio** (`target.optional == false`, `discovery.required == true` o `dialogue.required == true`): La misión se autocompleta (`true`) apenas se cumplen **todos** los objetivos obligatorios de los 3 ejes (targets con `optional ~= true`, discoveries con `required == true`, dialogues con `required == true`, incluyendo alternativa vampírica / Vampire Feed), ignorando cualquier objetivo opcional pendiente.
   * **Sin ningún objetivo obligatorio** (todos los targets tienen `optional == true`, todos los discoveries tienen `required ~= true` y todos los dialogues tienen `required ~= true`, con al menos un objetivo presente): La misión exige completar **todos** los `targets`, `discoveries` y `dialogues` presentes para autocompletarse (`true`).
2. **Completado Manual (`QuestLifecycle:CanManuallyCompleteQuest`):**
   * Solo retorna `true` en misiones aceptadas, no completadas ni fallidas, en modo **free-form puro (`0/0/0`)**.
   * Cualquier misión con al menos un `target`, `discovery` o `dialogue` retorna `false`.
3. **Semántica de Fallo (`QuestLifecycle:ResolveQuestCompletion`):**
   * Se elimina `FindMissedRequiredObjective` y la transición a `failed` por `discovery.required` o `dialogue.required` pendientes al resolver el completado.
   * Las únicas causas de fallo verificables en runtime permanecen: `stealthMode == "required"` (detección), `target.locationRequired == true` (eliminación fuera de área) y abandono cooperativo (`CoopTracker`).

### Consecuencias
* **Positivas:**
  * Máquina de estados más simple y uniforme en `src/QuestLifecycle.lua`.
  * Los jugadores nunca fallan una misión por cumplir objetivos fuera de orden antes de completar un diálogo o descubrimiento requerido.
  * Showcase III y misiones mixtas con objetivos opcionales se autocompletan limpiamente al cumplir sus objetivos obligatorios sin requerir intervención manual en el diario.
* **Negativas / Trade-offs:**
  * Los objetivos opcionales pasan a ser verdaderamente opcionales/bonus previos al cierre obligatorio: una vez cumplidos todos los obligatorios, la misión se cierra de inmediato y no permite seguir sumando opcionales ni completar manualmente antes de tiempo.
