# Mapa, Sigilo y Controles

> Capas de mapa sin spoilers, brillo ámbar en la brújula, reglas de sigilo (`No detectado`), atajos de teclado, requisitos, instalación y desarrollo.

[English](map-stealth-and-controls.md) | **Español** | [Volver al README](../../README.es.md)

---

## Áreas de Búsqueda, Ubicación y Descubrimiento en el Mapa Mundial (`M`)

- Muestra círculos aproximados de búsqueda por objetivo usando un desplazamiento aleatorio fijo (con escalado automático en mapas de ciudad o subzona), círculos naranja suave opcionales de ubicación capturada y áreas de descubrimiento en púrpura; los círculos desaparecen por objetivo al completar cada uno (así como al completar o desactivar la misión).
- Las tres capas (**Áreas de búsqueda**, **Ubicación** y **Descubrimiento**) están apagadas por defecto para el jugador y pueden activarse de forma independiente por misión en **MARCAS DEL MAPA** (mientras que **Mostrar marcas en el mapa: no recomendado** aparece en **DETALLES DE LA MISIÓN** si el Master marcó **Recomendar al jugador no mostrar marcas en el mapa**).
- **Mostrar en mapa** (`M`) permanece disponible siempre que haya mapa/área definida.
- **Brillo en Brújula:** Muestra un brillo dorado/ámbar en el borde de la brújula cuando te encuentras dentro de un área objetivo activa.

---

## Sigilo (`No detectado`)

- Usa el selector **Condición de Sigilo** en el editor (`Desactivado`, `Opcional` u `Obligatorio`) para registrar el sigilo como objetivo secundario o hacer que la misión falle inmediatamente al ser detectado.

---

## Controles (`Ajustes -> Controles -> RPQuest - Misiones Personalizadas`)

| Acción | Descripción |
| :--- | :--- |
| **Seleccionar Objetivo bajo Retícula (NPC)** | Registra el NPC vivo apuntado con la retícula en el borrador de la misión. |
| **Abrir / Cerrar Pestaña de Misiones Custom** | Abre o cierra el Diario directamente en la pestaña de **RPQuests**. |
| **Abrir / Alternar Pergaminos de Misión** | Abre o alterna entre los pergaminos de misión desbloqueados en el Lector de Lore de ESO. |

---

## Requisitos y Compatibilidad

- **Versión del Juego:** The Elder Scrolls Online (`APIVersion: 101051 101052`)
- **Librerías Externas:** Ninguna (`Zero-Dependency`)
- **SavedVariables:** `RPQuest_SavedVariables` (por cuenta / account-wide, aisladas por megaservidor)
- **Idiomas Soportados:** Inglés (`en`), Alemán (`de`), Español (`es`), Francés (`fr`), Japonés (`jp`), Ruso (`ru`), Chino Simplificado (`zh`)

---

## Instalación

1. Descarga la última versión publicada (o clona este repositorio).
2. Extrae la carpeta `RPQuest` dentro de tu directorio de AddOns de ESO:
   - **Windows:** `Documentos\Elder Scrolls Online\live\AddOns\RPQuest\`
   - **macOS:** `~/Documents/Elder Scrolls Online/live/AddOns/RPQuest/`
   - **Linux (Steam/Proton):** `<SteamLibrary>/steamapps/compatdata/306130/pfx/drive_c/users/steamuser/Documents/Elder Scrolls Online/live/AddOns/RPQuest/`
3. Verifica que `RPQuest.txt` quede directamente dentro de `AddOns/RPQuest/RPQuest.txt`.
4. Inicia ESO y activa **RPQuest** en el menú de **Add-Ons**. No requiere librerías adicionales.

---

## Estructura del Proyecto y Desarrollo

```text
RPQuest/
├── RPQuest.txt                  # Manifiesto oficial para ESO
├── RPQuest.lua                  # Punto de entrada y ciclo EVENT_ADD_ON_LOADED
├── Bindings.xml                 # Definición de atajos de teclado nativos
├── readme.txt                   # Readme de texto plano para el paquete ESOUI
├── LICENSE                      # Licencia GNU General Public License v3.0
├── lang/                        # Diccionarios de localización (en, de, es, fr, jp, ru, zh)
├── src/                         # Módulos del addon (Codecs, Correo, Runtime, Trackers, UI del Diario)
├── scripts/                     # Verificación, cumplimiento ESOUI, hooks y empaquetado ZIP
├── docs/
│   ├── esoui-description.bbcode # Descripción BBCode para la página de ESOUI
│   ├── manuals/                 # Manuales temáticos bilingües (EN + ES)
│   ├── release-checklist.md     # Checklist obligatorio de pre-release y promoción
│   ├── roadmap-references.md    # Notas de referencia de UX y funcionalidades
│   └── adr/                     # Registros de Decisiones de Arquitectura (MADR)
└── tests/                       # Ejecutor de pruebas unitarias herméticas (LuaJIT) y mocks de EsoUI
```

### Ejecutar Pruebas Unitarias
```bash
./scripts/check.sh
luajit tests/run.lua
./scripts/check-esoui.sh
```
