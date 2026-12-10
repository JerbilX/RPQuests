# Creación de Misiones

> Diseño de misiones personalizadas con objetivos de eliminación de NPCs y duelos con jugadores, condiciones de ubicación y puntos de descubrimiento ocultos.

[English](quest-creation.md) | **Español** | [Volver al README](../../README.es.md)

---

## Objetivos (Eliminación de NPCs y Duelos con Jugadores)

- Apunta a cualquier NPC vivo o a otro jugador y pulsa tu atajo **Seleccionar Objetivo bajo Retícula (NPC)**.
- **Duelos con Jugadores:** Los jugadores se registran como objetivos de duelo (`EVENT_DUEL_FINISHED`), contabilizando victorias locales y rendiciones del oponente e ignorando derrotas.
- **Acumulación y Gestión:** Capturar varias veces un mismo nombre se acumula (ej. `Imp x3`); distintos objetivos se gestionan desde el selector desplegable de objetivos (con botones para eliminar el objetivo seleccionado o todos).
- **Configuración por Objetivo:**
  - **Tamaño del área en el mapa:** `Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme`.
  - **Objetivo opcional:** Permite completar la misión cuando todos los obligatorios estén listos.
  - **Ubicación:** Usa **Capturar Ubic.** con radio `Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme` (`8m` / `23m` / `39m` / `54m` / `70m`) y casilla **Requerida** —desmarcada es opcional/en cualquier lugar, marcada falla la misión si se elimina fuera del radio.
  - **Mensajes Personalizados:** Escribe mensajes opcionales **Al eliminar objetivo** y **Al cumplir ubicación**.

---

## Puntos de Descubrimiento Ocultos

- Párate en un punto de exploración y pulsa el botón de icono **+** (**Agregar punto**) en la pestaña **Descubrimientos** del editor.
- **Radio de Detección:** Configúralo en `Diminuta` / `Pequeña` / `Mediana` / `Grande` / `Enorme` (`8m`, `23m`, `39m`, `54m` o `70m`).
- **Obligatorio y Orden:** Marca puntos como **Obligatorio** (`[Req]`), reordénalos con los botones de flecha arriba/abajo y activa **Orden secuencial (desbloquear puntos uno a uno)** para que los puntos bloqueados queden ocultos e inactivos hasta descubrir el anterior.
- **Mensaje de Descubrimiento:** Debes escribir un **Mensaje del Punto de Descubrimiento** antes de guardar, probar o enviar.
- **Pergamino Oculto (Opcional):** Despliega el sub-acordeón **Pergamino oculto** en un punto de descubrimiento, marca **Desbloquear pergamino al descubrir**, elige un estilo de pergamino e introduce **Título del pergamino** y **Texto del pergamino**. Al llegar al punto por primera vez se abre automáticamente `LORE_READER` y la nota queda disponible en **PERGAMINOS DESBLOQUEADOS** para releerla.
- **Visibilidad Sin Spoilers:** Los puntos permanecen ocultos en el mapa y la brújula por defecto para el jugador para evitar spoilers (los creadores ven las áreas de descubrimiento en púrpura automáticamente y los jugadores pueden activar **Descubrimiento** en **MARCAS DEL MAPA**).

---

## Temáticas y Mensaje al Completar

- **Iconos y Temáticas de Misión:** Etiqueta misiones con temáticas nativas (**Mano Negra**, **Buscar** o **Robar**).
- **Mensaje al completar (Opcional):** Añade un mensaje personalizado que se muestra al finalizar la misión.
