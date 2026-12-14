# G.T.P. – Gekitotsu Turf Pitch
> *"Impacto en la cancha / Impacto en el terreno: ¿Hasta dónde llegarías cuando el balón ya no es suficiente?"*

[![Godot Engine](https://img.shields.io/badge/Motor-Godot%203.6%20LTS%20(GLES2)-blue?logo=godot-engine)](https://godotengine.org/download/3.x/)
[![C++17](https://img.shields.io/badge/Núcleo%20Nativo-C%2B%2B17%20(GDExtension)-00599C?logo=c%2B%2B)](https://isocpp.org/)
[![Plataformas](https://img.shields.io/badge/Plataformas-Windows%20%7C%20Linux%20%7C%20macOS-lightgrey)](#guía-de-instalación-y-ejecución-windows-linux-y-macos)
[![Pruebas](https://img.shields.io/badge/Tests-26%2F26%20Passing%20(23%20GDScript%20%2B%203%20C%2B%2B)-brightgreen)](tests/run_tests.ps1)

---

## 📌 Resumen del Proyecto

**G.T.P. – Gekitotsu Turf Pitch** es un **RPG Deportivo y de Acción Arcade** que combina fútbol reglamentario **11 vs 11** en cancha FIFA 68 × 105 m, **combate callejero 1 vs 1** fluido con buffer de entradas y cancelaciones, y un **árbol binario narrativo auto-balanceado** con 8 desenlaces distintos. El jugador encarna a un canterano (por defecto **Ryu**) atrapado entre la disciplina del club profesional y la supervivencia en el callejón nocturno.

Arquitectura modular diseñada para **Godot 3.6 LTS (GLES2)** con núcleo acelerado en **C++17**:
* **Gameplay y Escenas en Godot (GDScript):** Partidos 11 vs 11, reglas oficiales de fútbol (tiros libres con barrera a 9.15 m, córners, saques de banda, offside, penaltis), árbitro con cono de visión, árboles de decisión tácticos, combate 1 vs 1, hub RPG, tienda, ficha de personaje, cinemáticas y configuración global.
* **Núcleo Nativo en C++17:** Simulación de físicas de balón (`BallPhysics`), fuerzas de disparo/pase y marcador (`FootballMechanics`), lógica de combate (`FighterCombatLogic`) y motor narrativo dinámico inspirado en DeSiGNAR (`DeSiGNARStoryTree`, `GekitotsuStoryManager`).
* **Rendimiento GLES2:** Optimizado para correr de forma fluida en **Windows, Linux y macOS**, incluso en equipos con gráficos integrados.

---

## 🚀 Guía de Instalación y Ejecución (Windows, Linux y macOS)

### 1. Requisitos y Enlaces Oficiales de Descarga

| Herramienta | Requerido para | Enlace Oficial |
|---|---|---|
| **Godot Engine 3.6 LTS (Standard)** | **Obligatorio** para jugar, editar y correr tests GDScript | [Descargar Godot 3.6 LTS](https://godotengine.org/download/3.x/) · [GitHub Releases 3.6-stable](https://github.com/godotengine/godot/releases/tag/3.6-stable) |
| **Git** | Clonar el repositorio | [Descargar Git](https://git-scm.com/downloads) |
| **Compilador C++17 + Make** *(opcional si solo juegas en Godot; necesario para compilar C++ y `make test-cpp`)* | Windows: **MSYS2 / MinGW-w64** o **WinLibs**<br>Linux: `build-essential` (`g++`, `make`)<br>macOS: **Xcode Command Line Tools** (`clang++`, `make`) | [MSYS2 (Windows)](https://www.msys2.org/) · [WinLibs MinGW (Windows)](https://winlibs.com/) · [CMake (opcional)](https://cmake.org/download/) |

> **Nota sobre Godot 3.6:** Usa la versión **Standard (GDScript)** de **Godot 3.6-stable** (no la versión Mono/.NET y no Godot 4.x). El proyecto utiliza el renderizador **GLES2**.

---

### 2. Clonar el Repositorio

```bash
git clone https://github.com/Dainel1709/GekitotsuTurfPitch.git
cd GekitotsuTurfPitch
```

---

### 3. Cómo Correr el Juego según tu Sistema Operativo

#### 🪟 Windows (PowerShell / CMD)
1. Descarga **Godot 3.6-stable (64-bit)** desde [godotengine.org/download/3.x](https://godotengine.org/download/3.x/) y descomprímelo (por ejemplo en `%USERPROFILE%\Downloads\Godot_v3.6-stable_win64\Godot_v3.6-stable_win64.exe`).
2. *(Opcional)* Define la variable de entorno `GODOT_PATH` o pasa `GODOT="..."` al comando:
```powershell
# Ejecutar el juego directamente (detecta Godot automáticamente en PATH, Downloads, Documents o Program Files):
.\make.cmd run

# Especificando la ruta de Godot manualmente:
.\make.cmd run GODOT="C:\ruta\a\Godot_v3.6-stable_win64.exe"

# Abrir el proyecto en el Editor de Godot 3.6 (recomendado la primera vez para poblar .import):
.\make.cmd editor

# O lanzar directamente sin make:
& "C:\ruta\a\Godot_v3.6-stable_win64.exe" --path .
```

#### 🐧 Linux (Ubuntu / Debian / Arch / Fedora)
1. Instala herramientas base y descarga **Godot 3.6-stable (Linux x86_64)** desde [GitHub Releases](https://github.com/godotengine/godot/releases/tag/3.6-stable) (o desde tu gestor de paquetes si ofrece `godot3`):
```bash
# Ubuntu / Debian (compilador C++17 y make):
sudo apt update && sudo apt install -y build-essential git

# Dar permisos de ejecución al binario descargado de Godot 3.6:
chmod +x ~/Downloads/Godot_v3.6-stable_x11.64
```
2. Ejecuta el juego o el editor:
```bash
# Ejecutar el juego (detecta godot3, godot o ~/Downloads/Godot_v3.6-stable_x11.64):
make run

# Especificando una ruta concreta:
make run GODOT=~/Downloads/Godot_v3.6-stable_x11.64

# Abrir en el Editor de Godot 3.6:
make editor

# Lanzar una escena específica (ej. partido directo o pelea callejera):
make run SCENE=scenes/FootballPitch.tscn
make run SCENE=scenes/FightArena.tscn
```

#### 🍎 macOS (Apple Silicon y Intel)
1. Instala **Xcode Command Line Tools** (`clang++` y `make`):
```bash
xcode-select --install
```
2. Descarga **Godot 3.6-stable (macOS Universal)** desde [godotengine.org/download/3.x](https://godotengine.org/download/3.x/) y arrastra `Godot.app` a `/Applications/`.
3. Ejecuta el juego o el editor:
```bash
# Ejecutar el juego (detecta /Applications/Godot.app/Contents/MacOS/Godot automáticamente):
make run

# Abrir en el Editor de Godot 3.6:
make editor

# Si colocaste Godot en otra ruta:
make run GODOT="/ruta/a/Godot.app/Contents/MacOS/Godot"
```

---

## ⚙️ Todos los Comandos de `Makefile` y CMake

El `Makefile` detecta automáticamente **Windows**, **Linux** y **macOS**. En Windows puedes usar `.\make.cmd <objetivo>` (que busca `mingw32-make` o `make` automáticamente).

| Comando | Descripción |
|---|---|
| `make help` | Muestra la ayuda rápida de comandos disponibles |
| `make run` | Ejecuta el juego en Godot 3.6 (`SCENE=...` y `GODOT=...` opcionales) |
| `make editor` | Abre el proyecto en el Editor de Godot 3.6 |
| `make test` | Ejecuta la **suite completa de 26 tests** (3 C++17 + 23 Godot 3.6 headless) |
| `make test-cpp` | Compila y ejecuta solo los 3 tests unitarios en C++17 |
| `make` / `make release` | Compila la biblioteca nativa C++17 en modo Release (`.dll` / `.so` / `.dylib`) |
| `make debug` | Compila la biblioteca nativa C++17 en modo Debug |
| `make clean` | Limpia los artefactos compilados de la plataforma actual |
| `make info` | Muestra plataforma detectada, compilador y destino binario |

### Alternativa con CMake + CTest (Windows / Linux / macOS)
```bash
cmake -S . -B build/cmake -DCMAKE_BUILD_TYPE=Release
cmake --build build/cmake
ctest --test-dir build/cmake --output-on-failure
```

---

## 🕹️ Modos de Juego y Mecánicas

### 1. Fútbol Oficial 11 vs 11 (`FootballPitch.tscn`)
* **Campo Reglamentario FIFA (68 × 105 m):**
  * Césped oficial de **68 m de ancho (X: ±34 m) × 105 m de largo (Z: ±52.5 m)**, líneas reglamentarias, área grande, área chica, estadio 3D (`EstadioProyect`) y porterías con colisión física real en **postes y larguero** (altura 2.44 m).
* **Plantillas 11 vs 11, Porteros y Rotación Táctica (`FootballPitch.gd` & `FootballAI.gd`):**
  * **Equipo Aliado (4-2-1-3 fija):** Ryu (`ST`) + 9 compañeros IA + portero aliado en su arco (`Z = +50.2`).
  * **Equipo Rival (rotación por jornada):** 10 jugadores de campo + portero rival (`Z = -50.2`), rotando entre **`4-4-2`**, **`5-2-3`**, **`4-3-3`** y **`5-3-2`**.
  * **Porteros mejorados:** Lectura de disparos entrantes vs. centros altos, posicionamiento estricto dentro del área chica sin atascarse en postes ni bloquear goles ya cruzados, desvíos seguros hacia banda y despejes limpios.
* **Disparos, Centros Sensibles a Pulsación y Tiros Libres (`Player.gd`, `MatchRules.gd`, `FootballBall.gd`):**
  * **Disparos y centros progresivos:** Toque rápido = remate colocado o centro corto/tenso; mantener pulsado = disparo potente (escalado por *Combate*, barra `TIRO` en `PitchHUD.gd`) o centro largo y bombeado con efecto lateral.
  * **Tiros libres completos:** Barrera rival reglamentaria a **9.15 m** (3–5 jugadores en zona de peligro `<= 38 m`, 1–2 en tiros lejanos) con salto al golpeo, subida de compañeros al área y apoyos en corto (`6–10 m`), control de efecto lateral (**efecto Magnus** con Izquierda/Derecha), disparo tenso descendente (Arriba) o elevado por encima de la barrera (Abajo).
* **Reglas de Fútbol 11 y Árbitro con Cono de Visión (`MatchRules.gd` & `Referee.gd`):**
  * Saque de banda, tiro de esquina, saque de meta, fuera de juego, tiro libre, penalti, ley de la ventaja y tarjetas **Amarilla / Roja** solo cuando el árbitro ve la falta.
* **Furia, Tiro Especial y Duelo en Cancha:**
  * **Tiro Especial (*Gekitotsu Shot*):** Al 100% de Furia, `Q` + Disparo (`L1` + Disparo).
  * **Duelo Superpuesto (*Pitch Brawl*):** Con Furia al 100% junto a un rival, `Q + W` (`L1 + R1`) inicia un duelo callejero 1 vs 1 sobre el partido.

### 2. Arena de Combate 1 vs 1 (`FightArena.tscn` & `Fighter.gd`)
* **Combate Callejero Fluido (inspirado en *Rollback Fighter*):**
  * Máquina de estados explícita (`IDLE`, `WALK`, `JUMP`, `ATTACK`, `BLOCK`, `DODGE`, `HITSTUN`, `BLOCKSTUN`, `KO`) y **buffer de entradas de 140 ms** (activo incluso durante `hitstop`).
  * **Cancelaciones (*Cancels*):** Enlace de combo de 6 golpes (*chain cancel*), cancelación hacia golpe fuerte/patada/especial (*Gekitotsu Breaker*), cancelación de movilidad (esquive/salto) y *landing cancel* tras ataque aéreo.
  * Bloqueo con `blockstun` escalado por ataque, mitigación por **Disciplina**, *cross-up* aéreo/esquive, auto-giro y peleas alternadas entre **Callejón (1 round)** y **Ring (2 rounds)**.

### 3. Progresión RPG, Liga de 8 Jornadas y Árbol Binario Narrativo (`MainGame.tscn` & `AdminStoryTree.tscn`)
* **Flujo completo:** Creación de jugador → Prólogo → Selección de Cantera (*Estudiantes de Mérida*, *FC Barcelona Juvenil*, *Real Madrid Castilla*) → 8 Jornadas de Liga (Fútbol 11v11 + Entrenamiento + Peleas Callejeras + Tienda RPG) → **8 Finales desbloqueables**.
* **Panel Admin Árbol Binario (`F12`):** Fondo oscuro opaco, cabecera estructurada sin solapamientos, leyenda de ramas (*Hijos Izquierdos* vs *Hijos Derechos*), visor DeSiGNAR en vivo y botones `SALTAR` a las 9 fases y 8 finales.

---

## 🎮 Controles (Exclusivos Flechas y Mando PS4/PS5/Xbox — sin WASD de movimiento)

| Acción | PlayStation (PS4/PS5) | Xbox / Estándar | Teclado |
|---|---|---|---|
| **Movimiento / Apuntado / Efecto Tiro Libre** | D-Pad / Stick Izquierdo | D-Pad / Stick Izquierdo | Flechas Direccionales (`↑ ↓ ← →`) |
| **Pase Corto / Tackle / Aceptar** | × (Cruz) | A | `Z` |
| **Pase en Profundidad / Hueco** | Δ (Triángulo) | Y | `S` |
| **Centro / Disparo\*** *(mantener para cargar)* | □ (Cuadrado) / ○ (Círculo) | X / B | `A` / `X` |
| **Sprint / Autopase (doble toque)** | R1 / R2 | RB / RT | `W` |
| **Pedir Balón / Control Orientado / Guardia** | L1 / L2 | LB / LT | `Q` |
| **Tiro Especial (Furia 100%)** | L1 + Disparo | LB + Disparo | `Q` + Disparo |
| **Duelo 1v1 en Cancha (Furia 100%)** | L1 + R1 | LB + RB | `Q` + `W` |
| **Cambiar Táctica** | SELECT / Share | View / Back | `Espacio` / `Tab` / `T` |
| **Pausar / Configuración** | START / Options | Menu / Start | `Enter` / `Esc` / `P` |
| **Frenar IA en Cancha (Test)** | — | — | `F` (toggle / `Shift+F`: pulso 1.5s) |
| **Panel Admin Árbol Narrativo** | — | — | `F12` |

*\*Alternable en **Configuración** entre **Clásico (FIFA)** (○ Disparo, □ Centro) y **Alternativo (PES / PPSSPP)** (□ Disparo, ○ Centro). En combate 1 vs 1: `A`/`Z` Combo, `X`/`S` Golpe Fuerte, `C` Patada, `A+X` Especial de Furia, `Q` Guardia, `W` Esquive, `↑` Salto.*

---

## 🧪 Pruebas Automatizadas (26 Tests: 3 C++17 + 23 Godot 3.6 Headless)

```bash
# Windows:
.\make.cmd test
# o directamente en PowerShell:
powershell -ExecutionPolicy Bypass -File tests\run_tests.ps1

# Linux / macOS:
make test
```

<details>
<summary>📋 Listado completo de los 26 tests incluidos</summary>

**C++17 (3):**
* `tests/test_ball_physics.cpp` — Físicas de disparo, vuelo, rebote, fricción, dribbling, estamina y fatiga.
* `tests/test_combat_mechanics.cpp` — Daño, cooldown, IA de combate y consecuencias narrativas en `DeSiGNARStoryTree`.
* `tests/test_goal_and_score.cpp` — Marcador C++, trayectorias de gol, pases PPSSPP, tácticas y `apply_match_result`.

**Godot 3.6 Headless / GDScript (23):**
* `tests/test_11v11_formations.gd` — Plantillas 11v11 (22 jugadores), 4-2-1-3 aliada, porteros en `Z = ±50.2`, rotaciones rivales y reinicio tras gol.
* `tests/test_football_ai.gd` — Velocidades de NPCs, `separation_radius` y posicionamiento de porteros.
* `tests/test_ai_attack_defend_zones.gd` — Presión progresiva, coberturas goal-side, desmarques e intercepciones por zonas.
* `tests/test_football11_rules_referee_and_trees.gd` — Árbitro con cono de visión, banda, córner, saque de meta, offside, penal y árboles tácticos.
* `tests/test_shots_and_free_kicks.gd` — Tiros potentes, sensibilidad de centros, barrera a 9.15 m, subida de compañeros, efecto Magnus y dinámica del portero.
* `tests/test_new_rules_and_visuals.gd` — Visión arbitral, saques por LB/RB, compactación/amplitud táctica y modo `pitch_brawl`.
* `tests/test_ball_3d_physics.gd` — Eje Y desbloqueado, arco parabólico, sombra, anti-levitación y recuperación fuera de límites.
* `tests/test_dribble_and_knock_on.gd` — Dribbling, giros de 180°, autopase largo, `kick_cooldown = 0.28` y botón L sin imán.
* `tests/test_freeze_and_assisted_pass.gd` — Congelamiento de IA con tecla `F`, pases asistidos/manuales y desmarque.
* `tests/test_pass_reception_and_fury_balance.gd` — Recepción limpia de pases y balance de carga de Furia.
* `tests/test_unified_stamina_and_brawl.gd` — Estamina unificada y transición a duelo superpuesto en cancha.
* `tests/test_referee_cards_and_league_cycle.gd` — Tarjeta Amarilla/Roja en duelos, guardado de liga y escalado por jornada.
* `tests/test_fight_arena_load.gd` — Combate arcade de 6 golpes, buffer 140 ms, *cancels*, *Gekitotsu Breaker* y *Gekitotsu Shot*.
* `tests/test_game_settings.gd` — Esquemas FIFA/PES, detección automática PS4/PS5/Xbox, foco de mando y `SettingsOverlay`.
* `tests/test_settings_menu.gd` — Modal de configuración y persistencia de controles, volumen y pantalla completa.
* `tests/test_menu_navigation_and_options.gd` — Navegación de menús principales y opciones.
* `tests/test_academy_logos.gd` — Escudos de canteras en `SELECT_ACADEMY` y limpieza en otras fases.
* `tests/test_admin_story_jump.gd` — Panel admin (`F12`), fondo opaco, cabecera sin solapes y saltos a las 9 fases y 8 finales.
* `tests/test_balanced_story_tree.gd` — Motor de balanceo narrativo DeSiGNAR y visor en vivo.
* `tests/test_hub_shop_rpg_and_post_fight_advance.gd` — Hub limpio, tienda de mejoras, ficha RPG y avance post-pelea.
* `tests/test_story_cinematic_transitions.gd` — Viñetas cinematográficas y transiciones visuales.
* `tests/test_story_endings.gd` — Evaluación y disparo de los 8 finales del árbol narrativo.
* `tests/test_training_and_career_flow.gd` — Modo entrenamiento y flujo completo de temporada.

</details>
