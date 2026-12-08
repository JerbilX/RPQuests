# Diario y Roles

> Integración en el Diario de Misiones (`J`), secciones con acordeón exclusivo (`Misiones`, `Pendientes`, `Preparando`, `Enviadas`, `Completadas`) y roles de Quest Master frente a Jugador.

[English](journal-and-roles.md) | **Español** | [Volver al README](../../README.es.md)

---

## Guía Rápida

1. **Crear una Misión:** Abre el Diario de Misiones (`J`), entra en la pestaña **RPQuests** y pulsa **+ Nueva**. Añade título e historia, apunta a NPCs con tu atajo de captura (o agrega puntos de descubrimiento ocultos y diálogos con NPCs) y guarda o pruébala localmente con **Probar**.
2. **Enviar al Jugador:** Ingresa la `@Cuenta` destinataria en el editor y pulsa **Enviar Misión** para enviarla directamente por correo in-game (requiere mismo megaserver y mismo idioma de cliente).
3. **Jugar y Reporte Automático:** El destinatario acepta o rechaza la misión desde **Pendientes**. El seguimiento, los avisos y las marcas opcionales del mapa funcionan automáticamente, y los resultados se envían por correo al Quest Master al completar o fallar.

---

## Roles: Quest Master vs. Jugador

- **Quest Master (Creador):** Redacta misiones personalizadas en **Preparando**, captura objetivos NPC o puntos de descubrimiento en el mundo, las prueba localmente con **Probar**, configura reglas opcionales o diálogos y envía contratos por correo in-game. Una vez enviados, sigue su estado en vivo y los resultados finales en **Enviadas**.
- **Jugador (Destinatario):** Recibe ofertas de misión en **Pendientes**, revisa la descripción y elige **Aceptar** o **Rechazar**. Las misiones activas se siguen automáticamente en el mundo y los resultados se envían por correo de vuelta al Quest Master sin copiar ni pegar nada.

---

## Secciones del Diario (Acordeón Exclusivo)

La pestaña **RPQuests** dentro del Diario de Misiones (`J`) usa un acordeón exclusivo: al expandir una sección, las demás se colapsan para mantener la lista ordenada (una sección activa permanece siempre expandida mientras existan misiones, y la última sección abierta y misión seleccionada se conservan entre sesiones):

- **Misiones:** Siempre visible en la parte superior de la lista (mostrando un mensaje claro cuando aún no recibiste misiones). Muestra tus misiones aceptadas y activas (incluyendo misiones `Fallidas` que pueden reiniciarse con **Reiniciar**). Selecciona una misión para ver **DETALLES DE LA MISIÓN** y **TAREAS**, alternar las casillas aplicables de **MARCAS DEL MAPA** (**Áreas de búsqueda** / **Ubicación** / **Descubrimiento**), activar/desactivar el seguimiento, ir al mapa (**Mostrar en mapa**), **Abandonar** o completarla manualmente con **Completar** (en misiones *free-form* puras sin objetivos/descubrimientos/diálogos o cuando los objetivos obligatorios estén cumplidos; omitir un descubrimiento o diálogo **Obligatorio** al resolver falla la misión).
- **Pendientes:** Ofertas entrantes esperando que las **Aceptes** o **Rechaces** (oculta cuando está vacía).
- **Preparando:** Borradores de misiones sin enviar que estás creando o editando como Quest Master (oculta cuando está vacía). También puedes copiar cualquier misión de **Preparando** o **Enviadas** hacia **Preparando** para crear un nuevo borrador editable, probarla localmente (**Probar**) o actualizar esquemas antiguos (**Migrar**).
- **Enviadas:** Contratos que ya enviaste por correo a jugadores (oculta cuando está vacía), mostrando `De:` / `Para:`, su ciclo de vida y resolución en vivo (`Enviada`, `Aceptada`, `Rechazada`, `Completada`, `Fallida`) y los resultados automáticos al finalizar o fallar (como `No detectado` frente a `Detectado` y objetivos opcionales).
- **Completadas:** Archivo de las misiones que ya terminaste (oculta cuando está vacía), incluyendo el resultado final de sigilo y objetivos opcionales.

---

## Tutorial Integrado

- Incluye un tutorial progresivo de 3 partes en Daggerfall (`TutorialQuest`) y modo local **Probar** para que puedas practicar la creación, el seguimiento y la resolución de misiones sin necesitar otro jugador.
