# RPQuest

[![Build](https://github.com/JerbilX/RPQuests/actions/workflows/ci.yml/badge.svg)](https://github.com/JerbilX/RPQuests/actions/workflows/ci.yml)
![Version](https://img.shields.io/badge/version-2.5.14-blue)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-orange)
![Dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)
![Languages](https://img.shields.io/badge/i18n-EN%20%7C%20DE%20%7C%20ES%20%7C%20FR%20%7C%20JP%20%7C%20RU%20%7C%20ZH-informational)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)
[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/Q7W02BAKN7)

[English](README.md) | **Español**

Addon nativo y **sin dependencias externas** (`Zero-Dependency`) para **The Elder Scrolls Online** (`APIVersion: 101051 101052`) que permite crear, jugar, completar y compartir **misiones personalizadas de rol (Roleplay / Custom Quests)** directamente dentro de la interfaz oficial del juego.

---

## Resumen y Manuales

- **Diario y Roles:** Pestaña nativa **RPQuests** en el Diario (`J`) con 6 secciones (`Showcase`, `Misiones`, `Pendientes`, `Preparando`, `Enviadas`, `Completadas`), flujos de Quest Master / Jugador y un **Showcase** interactivo de 3 partes en Daggerfall (aceptación individual, apertura automática de pergamino, reinicio y aviso al editar) — [Manual de Diario y Roles](docs/manuals/journal-and-roles.es.md)
- **Creación de Misiones:** Captura objetivos NPC o duelos bajo tu retícula, configura radios de ubicación y coloca puntos de descubrimiento ocultos secuenciales (con pergaminos desbloqueables opcionales) — además de una pestaña unificada **Flujo** (`Flow`) en el editor que lista descubrimientos, diálogos y objetivos en orden con reordenación `Subir`/`Bajar` y vista previa multi-mapa `[M]` guiada por pasos — [Manual de Creación de Misiones](docs/manuals/quest-creation.es.md)
- **Diálogos y Pergaminos:** Inyecta líneas personalizadas, pergaminos desbloqueables y alternativas de `Feed` para Vampiro Etapa 4 en hasta 4 NPCs nativos, y muestra briefings con casillas de objetivos y sección `MISIÓN COMPLETADA` en 11 estilos de `LORE_READER` — [Manual de Diálogos y Pergaminos](docs/manuals/dialogues-and-parchments.es.md)
- **Correo y Co-op:** Envío automático 1-a-1 por correo in-game (`RPQP`, `RPQC1`), sincronización de perfil de mundo (`RPQW1`) y compartición cooperativa de 2–4 jugadores (por grupo o `@Cuenta`, con tether de 60m al primer encuentro y timer de 15s) — [Manual de Correo y Co-op](docs/manuals/mail-and-coop.es.md)
- **Mapa, Sigilo y Controles:** Capas de mapa sin spoilers, brillo ámbar en brújula, reglas de sigilo (`No detectado`), atajos, instalación y desarrollo — [Manual de Mapa, Sigilo y Controles](docs/manuals/map-stealth-and-controls.es.md)

---

## Notas

- **Ocultamiento de identidad de PNJ:** Solo aplica al cliente local con RPQuest instalado. Los addons de terceros de marcos de unidad que leen nombres de PNJ directamente (por ejemplo `GetUnitName("reticleover")`) quedan fuera de alcance, según ADR-0029.

---

## Requisitos e Instalación Rápida

- **Versión del Juego:** The Elder Scrolls Online (`APIVersion: 101051 101052`) · **Librerías Externas:** Ninguna (`Zero-Dependency`) · **SavedVariables:** `RPQuest_SavedVariables`
- **Idiomas Soportados:** `en`, `de`, `es`, `fr`, `jp`, `ru`, `zh`
- **Instalación:** Extrae `RPQuest/` en tu carpeta `live/AddOns/` de ESO (quedando `RPQuest/RPQuest.txt` directamente dentro) y actívalo en el menú **Add-Ons**. Consulta las rutas por sistema operativo en [Mapa, Sigilo y Controles](docs/manuals/map-stealth-and-controls.es.md#instalación).

---

## Transparencia de IA y Créditos

- **Autor:** [JerbilX](https://github.com/JerbilX)
- **Uso de IA (AI Disclosure):** Durante el desarrollo se utilizaron asistentes de programación con IA para apoyar la redacción de código Lua, refactorización, localización, documentación y pruebas unitarias. Todo el diseño funcional, decisiones de arquitectura, pruebas dentro del juego y revisión final fueron dirigidos y verificados por el autor.
- **Soporte:** [![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/Q7W02BAKN7)
