# Mal Presentimiento: Essel

Juego narrativo de terror psicológico en primera persona con estética retro PS1 / CRT, desarrollado en **Godot Engine 4.3+** (GDScript, renderizador Forward+).

El proyecto abarca la historia completa de Patrick a lo largo de **7 actos**, combinando exploración atmosférica, secuencias narrativas, persecuciones, zonas oníricas, un sistema anatómico de lesiones, combate contra jefe con QTE y un prototipo shooter estilo DOOM.

---

## Requisitos previos

- **Godot Engine 4.3 o superior** (versión **Standard**, no requiere .NET/C#).
  - Descarga directa: [godotengine.org/download](https://godotengine.org/download/)
  - Instalación rápida en Windows (PowerShell):
    ```powershell
    winget install GodotEngine.GodotEngine
    ```
- GPU compatible con Vulkan (**Forward+**).

---

## Cómo ejecutar y probar el juego

### 1. Acceso rápido en Windows (doble clic)
- **`Jugar.bat`**: abre el juego directamente con doble clic (requiere Godot 4 instalado).
- **`ProbarTests.bat`**: ejecuta la suite de pruebas automáticas headless y muestra el resultado en consola.

### 2. Desde el Editor de Godot (recomendado para desarrollo)
1. Abre Godot 4 y haz clic en **Importar** seleccionando `project.godot`.
2. Pulsa **`F5`** para ejecutar el proyecto completo desde el menú principal (`res://scenes/main_menu.tscn`).
   - El menú principal incluye **accesos directos a cada acto** (`Acto 2` a `Acto 7` y `Zona 1: Cuarto de Ojos`) para probar cualquier sección directamente sin recorrer toda la historia.
3. Pulsa **`F6`** para ejecutar únicamente la escena que tengas abierta en ese momento.

### 3. Desde la terminal (CLI)
Con `godot` / `godot_console` disponible en el `PATH`:

```powershell
# Ejecutar el juego completo
godot --path .

# Ejecutar una escena específica directamente
godot --path . res://scenes/acts/act5_boss.tscn

# Exportar ejecutable standalone (.exe) para compartir con amigos sin Godot
godot_console --headless --path . --export-release "Windows Desktop" builds/MalPresentimientoEssel.exe
```

### 4. Pruebas automáticas (headless)
El proyecto incluye un script de verificación automatizada en [`tests/verify_scenes.gd`](tests/verify_scenes.gd) que valida sin interfaz gráfica:
- Estado global (`GameState`) y persistencia en `user://endings.cfg`.
- Sistema anatómico (`BodySystem`: fracturas, sangrado, vendas, férulas, calmantes, Gatorade y zonas objetivo).
- Audio procedural y voces (`SoundManager` y buses `Voice` / `DemonVoice`).
- Shader global (`PixelOverlay`) y guardado de opciones (`user://settings.cfg`).
- Carga e instanciación de las 15 escenas del proyecto.
- Comportamiento de `HUD`, `Player` y el flujo principal de los Actos 1 al 7.

Para ejecutarlo:

```powershell
godot --headless --path . --script res://tests/verify_scenes.gd
```

Si todo pasa correctamente, la salida termina con `=== VERIFICACIÓN COMPLETA: OK ===` y código de salida `0`.

---

## Controles

| Acción | Tecla / Entrada |
| :--- | :--- |
| Moverse | `W A S D` o Flechas direccionales |
| Mirar | Ratón (clic izquierdo captura el cursor) |
| Liberar cursor / Cerrar opciones | `Esc` |
| Correr (Sprint) | `Shift` |
| Interactuar / Golpear / Disparar | `E`, `Espacio` o Clic Izquierdo |
| Empujar / Esquive (Dash) / Reflejar orbe | `Q` o Clic Derecho (en combate) |
| Equilibrar pizzas (Acto 1) | `A` / `D` |
| Cambiar zona objetivo (Cabeza / Torso / Brazos / Piernas) | `Tab` |
| Curación inteligente (prioriza la herida más urgente) | `F` |
| Usar Venda / Férula / Calmante / Gatorade | `1` / `2` / `3` / `4` |

---

## Actos de la historia

1. **Acto 1 — Bus nocturno y Calles** (`act1_bus.tscn`, `act1_streets.tscn`): lectura de mensajes en el teléfono, caminata nocturna, recolección de Gatorade, botiquín y minijuego de equilibrio con 3 pizzas.
2. **Acto 2 — Casa de Aioria Mujer** (`act2_house.tscn`): interacción con Angela y Aioria Mujer, dosis de LSD, voces distorsionadas, teléfono corrupto y confrontación.
3. **Acto 3 — El Cuarto** (`act3_room.tscn`): escape del semi-demonio hacia la puerta y transición al cuarto vacío de 4 paredes.
4. **Acto 4 — Backrooms y Cuarto de Ojos** (`act4_backrooms.tscn`, `act4_eyes_room.tscn`): pasillos Nivel 0 con 61 flashbacks y persecución; seguido de zonas oníricas estilo *Yume Nikki* (Nexo de Ojos, Muelle Negro y Pasillo de TVs).
5. **Acto 5 — Jefe Final: ESSEL** (`act5_boss.tscn`): combate en arena con cobertura tras pilares, daño localizado por extremidad, desvío de proyectiles y QTE.
6. **Acto 6 — El Hospital** (`act6_hospital.tscn`): epílogo en cama de hospital, lectura del teléfono roto y acceso al desenlace o al escape.
7. **Acto 7 — Escape DOOM** (`act7_doom_streets.tscn`): prototipo shooter retro por las calles infestadas de demonios hasta recuperar las pertenencias en la casa de Aioria Mujer.

### Finales desbloqueables (`user://endings.cfg`)
- **Final 1:** *PRESO (No eran demonios)*
- **Final 2:** *EL HOSPITAL (Canónico)*
- **Final 3:** *TODO ES IA (Secreto)*
- **Final 4:** *ES COMÚN (Bucle Eterno)*

---

## Arquitectura del proyecto

```text
mal-viaje-godot/
├── project.godot          # Configuración principal (Godot 4.3, Forward+, autoloads e inputs)
├── assets/
│   ├── 3d/                # Modelos .glb/.blend y entornos (Gran Vía, Backrooms, demonios, ojos)
│   ├── audio/             # Voces del viaje y voz demoníaca
│   ├── flashbacks/        # 61 imágenes para secuencias de flashbacks
│   ├── sprites/           # Manos en primera persona, objetos (Gatorade, LSD, pizzas)
│   ├── ui/                # Tema visual retro (retro_theme.tres)
│   └── video/             # Clips multimedia
├── scenes/
│   ├── main_menu.tscn     # Menú principal con selector de actos y contador de finales
│   ├── acts/              # Escenas de los Actos 1 al 7
│   ├── player/            # Escena del jugador FPS (player.tscn)
│   └── ui/                # HUD, menú de opciones, pixel overlay y nametags 3D
├── scripts/
│   ├── game_state.gd      # Autoload: estado global, opciones y finales persistentes
│   ├── sound_manager.gd   # Autoload: audio procedural + buses Voice y DemonVoice
│   ├── main_menu.gd       # Lógica del menú principal
│   ├── acts/              # Controladores de cada acto
│   ├── player/            # Controlador FPS con head-bobbing, dash y modo estático
│   ├── systems/           # BodySystem (extremidades, sangrado, fracturas, dolor, estamina)
│   └── ui/                # HUD, opciones, overlay de grietas y pixelado global
├── shaders/
│   ├── global_pixelate.gdshader   # Pixelado y cuantización de color retro (180p–480p)
│   ├── ps1_psychosis.gdshader     # Aberración cromática, CRT, viñeta y tinte psicótico
│   └── texture_pixelate.gdshader  # Pixelado por textura
└── tests/
    └── verify_scenes.gd   # Suite de verificación headless
```

---

## Flujo de desarrollo recomendado

- Antes de hacer commit o push de cambios en escenas o scripts, ejecuta la verificación headless:
  ```powershell
  godot --headless --path . --script res://tests/verify_scenes.gd
  ```
- Las configuraciones locales de usuario (`user://settings.cfg` y `user://endings.cfg`) se guardan fuera del repositorio (en `%APPDATA%\Godot\app_userdata\` en Windows).
- La caché `.godot/` y respaldos de Blender (`*.blend1`, `*.blend2`) ya están excluidos en `.gitignore`.
