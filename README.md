# G.T.P. – Gekitotsu Turf Pitch
> *"Impacto en la cancha / Impacto en el terreno: ¿Hasta dónde llegarías cuando el balón ya no es suficiente?"*

[![Godot Engine](https://img.shields.io/badge/Motor-Godot%203.6%20GLES2-blue?logo=godot-engine)](https://godotengine.org/)
[![C++17](https://img.shields.io/badge/Núcleo%20Nativo-C%2B%2B17%20(GDExtension)-00599C?logo=c%2B%2B)](https://isocpp.org/)
[![Género](https://img.shields.io/badge/Género-RPG%20Deportivo%20%2F%20Acción%20Arcade-orange)](https://github.com/)
[![Pruebas](https://img.shields.io/badge/Tests-25%2F25%20Passing%20(22%20GDScript%20%2B%203%20C%2B%2B)-brightgreen)](tests/run_tests.ps1)

---

## 📌 Resumen del Proyecto

**G.T.P. – Gekitotsu Turf Pitch** es un **RPG Deportivo y de Acción Arcade** que combina fútbol reglamentario **11 vs 11** en perspectiva cenital, **combate callejero 1 vs 1** estilo *beat 'em up*, y un **árbol narrativo auto-balanceado** con 8 desenlaces distintos. El jugador encarna a un canterano (por defecto **Ryu**) atrapado entre la disciplina de un club profesional y la supervivencia en el callejón nocturno.

Arquitectura modular diseñada para **Godot 3.6 (GLES2)** con núcleo acelerado en **C++17**:
* **Gameplay y Escenas en Godot (GDScript):** Partidos 11 vs 11, reglas oficiales de fútbol, árbitro con cono de visión, árboles de decisión tácticos, combate 1 vs 1, hub RPG, tienda, ficha de personaje, cinemáticas y configuración global.
* **Núcleo Nativo en C++17:** Simulación de físicas de balón (`BallPhysics`), fuerzas de disparo/pase y marcador (`FootballMechanics`), lógica de combate (`FighterCombatLogic`) y motor narrativo dinámico inspirado en DeSiGNAR (`DeSiGNARStoryTree`, `GekitotsuStoryManager`).
* **Rendimiento GLES2:** Optimizado para hardware de especificaciones contenidas en PC/Windows, Linux y macOS.

---

## 🕹️ Modos de Juego y Mecánicas

### 1. Fútbol Oficial 11 vs 11 (`FootballPitch.tscn`)
* **Campo Reglamentario FIFA (68 × 105 m):**
  * Césped oficial de **68 m de ancho (X: ±34 m) × 105 m de largo (Z: ±52.5 m)**, líneas reglamentarias, área grande, área chica, estadio 3D (`EstadioProyect`) y base exterior (`StadiumGround` 220 × 260 m).
  * Porterías con colisión física real en **postes y larguero** (altura 2.44 m) para rebotes 3D auténticos (`GoalArea.gd`).
* **Plantillas 11 vs 11 y Rotación Táctica (`FootballPitch.gd`):**
  * **Equipo Aliado (4-2-1-3 fija):** Ryu como delantero centro (`ST`) + 9 compañeros IA (`LB, LCB, RCB, RB, LDM, RDM, CAM, LW, RW`) + 1 portero aliado.
  * **Equipo Rival (rotación por jornada):** 10 jugadores de campo + 1 portero alternando entre **`4-4-2`**, **`5-2-3`**, **`4-3-3`** y **`5-3-2`** con escalado progresivo de ritmo según la jornada de liga.
* **Árboles de Decisión Tácticos por Posición (`TacticalDecisionTree.gd` & `FootballAI.gd`):**
  * Comportamiento diferenciado para 8 familias posicionales: **GK, CB, FB, CDM, CM, CAM, WING, ST**.
  * Basculación de líneas en ataque (amplitud por bandas) y repliegue defensivo compacto manteniendo separación mínima y respeto a la línea del portero.
* **Reglas de Fútbol 11 y Árbitro con Cono de Visión (`MatchRules.gd` & `Referee.gd`):**
  * **Saque de banda** (ejecutado por `LB`/`RB` sin fuera de juego), **tiro de esquina**, **saque de meta**, **fuera de juego (offside)**, **tiro libre**, **penalti** y **ley de la ventaja**.
  * **Visión arbitral:** El árbitro posee un cono de visión direccional (`<= 18 m` frontal o `<= 2.5 m` cercano). Las faltas fuera de su visión no se sancionan; las vistas aplican **Tarjeta Amarilla** y **Doble Amarilla / Tarjeta Roja** con expulsión real del jugador.
* **Física 3D del Balón (`FootballBall.gd`):**
  * Simulación en `RigidBody` con eje Y desbloqueado para arcos parabólicos, gravedad calibrada, protección anti-levitación, recuperación automática fuera del estadio y sombra proyectada dinámica (`BallShadow`).
* **Conducción, Pases, Estamina Unificada y Furia (`Player.gd`):**
  * **Dribbling fluido y autopase (*Knock-on*):** Giros de 180° sin efecto catapulta y doble toque en Sprint (`W` / `R1`) para autopase largo con aceleración temporal.
  * **Pases asistidos y control orientado:** Pase corto raso (`Z` / Cruz), centro bombeado (`X` / Círculo), pase al hueco (`S` / Triángulo), disparo cargado (`A` / Cuadrado) y petición de pase / recepción orientada (`Q` / `L1`).
  * **Tiro Especial (*Gekitotsu Shot*):** Al 100% de Furia, **`Q` + Disparo** (`L1` + Disparo) desata un remate de altísima velocidad (>30 m/s).
  * **Duelo Superpuesto en Cancha (*Pitch Brawl*):** Con Furia al 100% junto a un rival, **`Q + W` (`L1 + R1`)** dispara una transición cinematográfica (zoom en `PitchCamera.gd` + flash en `PitchHUD.gd`) hacia un duelo 1 vs 1 sobre el partido. El 1.º duelo conlleva **Tarjeta Amarilla** (y aturdimiento del rival); el 2.º duelo provoca **Tarjeta Roja** y descalificación.
* **Modo Entrenamiento (`TRAINING`):** Práctica libre en cancha seleccionable desde el Hub sin árbitro ni consecuencias de liga.
* **HUD y Cronómetro (`PitchHUD.gd`):** Partido reglamentario de 90:00 minutos (180 s reales), marcador compacto, selector rápido de tácticas (`Equilibrado`, `Ofensivo`, `Defensivo`), diagrama visual de controles (`ControlsDiagramBuilder.gd`) y menú de pausa.

---

### 2. Arena de Combate 1 vs 1 (`FightArena.tscn` & `Fighter.gd`)
* **Combate Arcade (*Beat 'em Up*):**
  * Cadena de combo de 6 golpes progresivos con *hitstop*, *hitstun*, *knockback* y elevación vertical (*bounce*).
  * **Animaciones 3D de reacción al impacto:** Respuesta diferenciada para golpes ligeros (`recibirgolpemedioarriba.glb`), patadas/aéreos (`recibirgolpemedio.glb`) y golpes fuertes/especiales (`recibirgolpecara.glb`), además de caída KO (`caidaatras.glb`).
  * Bloqueo direccional con mitigación escalada por **Disciplina** y carga defensiva de **Furia**.
  * Esquive rápido, ataques aéreos, IA reactiva (guardia tras racha de golpes, evasión ante Furia 100% y encadenamiento de combos/patadas/pesados) y escalado de daño/furia por estadística de **Combate**.
  * **Golpe Especial (*Gekitotsu Breaker*):** Al 100% de Furia, consume la barra para infligir daño masivo con `520 px/s` de empuje.
* **Escenarios y Sistema de Rounds:**
  * Las peleas callejeras alternan entre **Callejón (1 round)** y **Ring clandestino (2 rounds con marcador `RoundLabel` y reinicio de luchadores entre rounds vía `reset_for_new_round()`)**, además del modo superpuesto (`is_pitch_brawl`) durante los partidos.

---

### 3. Progresión RPG, Liga de 8 Jornadas y Árbol Narrativo (`MainGame.tscn`)
* **Flujo de Carrera Completo:**
  1. **Creación del jugador (`CREATE_PLAYER`)** y **Prólogo cinemático (`PROLOGUE_HIT`)**.
  2. **Selección de cantera (`SELECT_ACADEMY`)** con escudos oficiales: *Estudiantes de Mérida*, *FC Barcelona Juvenil* y *Real Madrid Castilla*.
  3. **Temporada de Liga (8 Jornadas):** Alternancia entre partidos oficiales, entrenamiento, decisiones nocturnas (*Cantera* vs *Callejón*), peleas clandestinas y eventos críticos (**Oferta J4**, **Emboscada J6**, **Decisión Post-J8**, **Pelea Final**).
* **Árbol Narrativo Auto-Balanceado (DeSiGNAR):**
  * Recalcula dinámicamente el puntaje futbolístico (`F`) frente al callejero (`C`) inclinando la historia entre 3 ramas activas: **Rama Élite Deportiva**, **Rama Doble Vida** y **Rama Submundo Callejero**.
  * **8 Finales Desbloqueables:**
    * `GOLDEN_BOY_CHAMPION` — Campeón de Liga + líder en G+A (Final Supremo)
    * `LEAGUE_CHAMPION` — Campeón de Liga y ascenso al primer equipo
    * `PRO_RUNNER_UP` — Subcampeón y ascenso profesional
    * `RELEASED_BAD` — Liberado del club (3.º lugar o inferior)
    * `PRO_FIGHTER_EARLY` — Contrato de peleador profesional en Jornada 4
    * `PRO_FIGHTER_J8` — Campeón del ring tras la Pelea Final en Jornada 8
    * `EXPELLED_EARLY` — Expulsado por indisciplina / tarjetas rojas
    * `HOSPITAL_DREAM_BAD` — Derrota en la emboscada nocturna (Final Trágico)
* **Herramientas del Hub y Utilidades:**
  * **Tienda de Mejoras:** Compra de potenciadores de Disciplina, Combate y Reputación con el dinero ganado.
  * **Ficha de Personaje (RPG):** Nivel, estadísticas, registro de liga, goles, asistencias y G+A.
  * **Menú de Configuración Global (`SettingsMenu.tscn` / `SettingsOverlay`):** Esquema de controles FIFA/PES, volumen de Música y SFX, pantalla completa y persistencia automática en `user://savegame.json`.
  * **Panel de Administrador (`AdminStoryTree.tscn` — tecla `F12`):** Visor en vivo del árbol narrativo, ajustes rápidos de stats y saltos directos a cualquiera de las 9 fases y 8 finales para pruebas.

---

## 🎮 Controles

Compatibilidad nativa con **teclado** y mandos **PlayStation (DualShock 4 / DualSense USB & Bluetooth)** y **Xbox / XInput**, con detección automática en `GameSettings.gd`:

| Acción | PlayStation (PS4/PS5) | Xbox / Estándar | Teclado |
|---|---|---|---|
| **Movimiento** | D-Pad / Stick Izquierdo | D-Pad / Stick Izquierdo | Flechas Direccionales |
| **Pase Corto / Tackle / Aceptar** | × (Cruz) | A | `Z` |
| **Pase en Profundidad** | Δ (Triángulo) | Y | `S` |
| **Centro / Disparo\*** | □ (Cuadrado) / ○ (Círculo) | X / B | `A` / `X` |
| **Sprint / Autopase (doble toque)** | R1 / R2 | RB / RT | `W` |
| **Pedir Balón / Control Orientado** | L1 / L2 | LB / LT | `Q` |
| **Tiro Especial (Furia 100%)** | L1 + Disparo | LB + Disparo | `Q` + Disparo |
| **Duelo 1v1 en Cancha (Furia 100%)** | L1 + R1 | LB + RB | `Q` + `W` |
| **Cambiar Táctica** | SELECT / Share | View / Back | `Espacio` / `Tab` / `T` |
| **Pausar / Configuración** | START / Options | Menu / Start | `Enter` / `Esc` / `P` |
| **Frenar IA en Cancha (Test)** | — | — | `F` (normal: toggle / Shift: pulso 1.5s) |
| **Panel Admin Árbol Narrativo** | — | — | `F12` |

*\*Alternable en tiempo real desde **Configuración** entre **Clásico (FIFA)** (○ Disparo, □ Centro) y **Alternativo (PES / PPSSPP)** (□ Disparo, ○ Centro).*

---

## 🛠️ Stack Tecnológico y Autoloads

* **Motor:** Godot Engine 3.6 (renderizador GLES2).
* **Núcleo C++:** C++17 (`src/core/`, `src/physics/`, `src/story/`), compilable con **Makefile** (`mingw32-make` / `make`) o **CMake 3.20+**.
* **Singletons (Autoload) configurados en `project.godot`:**
  * `GameSettings` (`scripts/autoload/GameSettings.gd`): Detección de mandos PS4/PS5/Xbox, mapeos SDL, esquemas de control, audio/pantalla, estado narrativo y persistencia en `user://savegame.json`.
  * `SettingsOverlay` (`scenes/SettingsMenu.tscn`): Modal global de configuración accesible desde menús y pausa.
  * `PlayerStatsHUD` (`scripts/PlayerStatsHUD.gd`): Barra superior compacta de estadísticas persistente durante la temporada activa.

---

## 📂 Estructura del Repositorio

```text
📦 GekitotsuTurfPitch
 ┣ 📂 assets/                        # Modelos 3D (.glb), fuentes (.ttf), texturas, logos y audio
 ┣ 📂 bin/                           # Bibliotecas compiladas C++ y manifiesto .gdextension
 ┣ 📂 scenes/                        # Escenas de Godot (.tscn) y temas tipográficos
 ┃ ┣ 📜 TitleScreen.tscn             # Pantalla de título con navegación completa por mando
 ┃ ┣ 📜 MainGame.tscn                # Hub RPG, narrativa por viñetas, tienda y ficha de personaje
 ┃ ┣ 📜 FootballPitch.tscn           # Estadio FIFA 68x105m para partidos 11v11 y entrenamiento
 ┃ ┣ 📜 FootballBall.tscn            # Balón físico 3D con sombra dinámica
 ┃ ┣ 📜 FightArena.tscn              # Arena de combate arcade 1 vs 1 (callejero y pitch brawl)
 ┃ ┣ 📜 StreetArena3D.tscn           # Escenario 3D urbano para las peleas callejeras
 ┃ ┣ 📜 SettingsMenu.tscn            # Overlay global de configuración (controles, audio, pantalla)
 ┃ ┗ 📜 AdminStoryTree.tscn          # Panel de depuración y saltos del árbol narrativo (F12)
 ┣ 📂 scripts/                       # Lógica en GDScript
 ┃ ┣ 📂 autoload/GameSettings.gd     # Singleton de controles, guardado y motor de balanceo
 ┃ ┣ 📜 FootballPitch.gd             # Gestión de plantillas 11v11 y rotaciones tácticas
 ┃ ┣ 📜 FootballAI.gd                # IA de campo y porteros, recepción, desmarque y fatiga
 ┃ ┣ 📜 TacticalDecisionTree.gd      # Árboles de decisión tácticos por familia posicional
 ┃ ┣ 📜 KitPaletteManager.gd         # Carga de animaciones, LOD de cancha, sombras y paletas toon
 ┃ ┣ 📜 MatchRules.gd                # Reglas oficiales de Fútbol 11 y jugadas a balón parado
 ┃ ┣ 📜 Referee.gd                   # Árbitro en cancha con cono de visión y tarjetas
 ┃ ┣ 📜 Player.gd                    # Controlador de Ryu: dribbling, pases, furia y pitch brawl
 ┃ ┣ 📜 FootballBall.gd              # Físicas 3D del balón y anti-levitación
 ┃ ┣ 📜 GoalArea.gd                  # Detección de goles, colisiones de postes y reinicio 11v11
 ┃ ┣ 📜 PitchCamera.gd               # Cámara cenital dinámica + zoom cinematográfico de duelo
 ┃ ┣ 📜 PitchHUD.gd                  # Marcador, reloj 90 min, tarjetas, tácticas y pausa
 ┃ ┣ 📜 Fighter.gd / FightArena.gd   # Sistema de combate arcade 1 vs 1 y HUD de pelea
 ┃ ┣ 📜 MainGame.gd / TitleScreen.gd # Flujo de carrera, viñetas, tienda, ficha RPG y menús
 ┃ ┣ 📜 AdminStoryTree.gd            # Controlador del panel administrador (F12)
 ┃ ┣ 📜 SettingsMenu.gd              # Controlador del modal de configuración
 ┃ ┣ 📜 PlayerStatsHUD.gd            # Barra superior compacta de estadísticas de temporada
 ┃ ┗ 📜 ControlsDiagramBuilder.gd    # Generador visual de diagramas de mando/teclado
 ┣ 📂 shaders/                       # Shaders GLES2 (toon street, outline, blob shadow, césped y estadio)
 ┣ 📂 src/                           # Código fuente C++17 (ball/football/combat mechanics y story tree)
 ┣ 📂 tests/                         # 25 tests automatizados (22 GDScript + 3 C++) y runner PowerShell
 ┃ ┗ 📜 run_tests.ps1                # Ejecutor unificado para C++17 + Godot 3.6 headless
 ┣ 📜 CMakeLists.txt                 # Build nativo CMake + integración CTest
 ┣ 📜 Makefile / make.cmd            # Build nativo rápido (release, debug, test-cpp, clean)
 ┣ 📜 project.godot                  # Configuración del proyecto Godot 3.6
 ┗ 📜 README.md                      # Documentación del proyecto
```

---

## ⚙️ Ejecución y Compilación Rápida (`Makefile` / CMake)

### Opción A: Makefile (Windows `make` / `mingw32-make` / `.\make.cmd`, Linux y macOS)
```powershell
# Ejecutar el juego en Godot 3.6:
make run              # o .\make.cmd run (opcional: SCENE=scenes/FootballPitch.tscn)

# Abrir el proyecto en el Editor de Godot 3.6:
make editor           # o .\make.cmd editor

# Ejecutar la suite completa de 25 tests (C++17 + Godot headless):
make test             # o .\make.cmd test

# Compilar biblioteca compartida C++17 en modo Release:
make                  # o .\make.cmd / mingw32-make

# Compilar y ejecutar solo los 3 tests unitarios en C++:
make test-cpp
```

### Opción B: CMake + CTest
```powershell
cmake -S . -B build/cmake -DCMAKE_BUILD_TYPE=Release
cmake --build build/cmake
ctest --test-dir build/cmake --output-on-failure
```

---

## 🧪 Pruebas y Validación Automatizada (25 Tests)

El proyecto cuenta con **25 pruebas automatizadas** (**3 en C++17** y **22 en Godot 3.6 headless**):

### Ejecución completa (recomendado en Windows)
```powershell
# Ejecuta los 3 tests C++17 y los 22 tests headless de Godot 3.6:
powershell -ExecutionPolicy Bypass -File tests\run_tests.ps1

# O especificando la ruta explícita del ejecutable de Godot 3.6:
powershell -ExecutionPolicy Bypass -File tests\run_tests.ps1 -GodotPath "C:\ruta\a\Godot_v3.6-stable_win64.exe"
```

### Ejecución individual de tests headless (Godot 3.6)
```powershell
godot --no-window --quit --path . -s tests/test_11v11_formations.gd
godot --no-window --quit --path . -s tests/test_football11_rules_referee_and_trees.gd
godot --no-window --quit --path . -s tests/test_balanced_story_tree.gd
godot --no-window --quit --path . -s tests/test_hub_shop_rpg_and_post_fight_advance.gd
```

<details>
<summary>📋 Listado completo de los 25 tests incluidos</summary>

**C++17 (3):**
* `tests/test_ball_physics.cpp` — Físicas de disparo, vuelo, rebote, fricción, dribbling, estamina y fatiga.
* `tests/test_combat_mechanics.cpp` — Daño, cooldown, IA de combate y consecuencias narrativas en `DeSiGNARStoryTree`.
* `tests/test_goal_and_score.cpp` — Marcador C++, trayectorias de gol, pases PPSSPP, tácticas y `apply_match_result`.

**Godot 3.6 Headless / GDScript (22):**
* `tests/test_11v11_formations.gd` — Plantillas 11v11 (22 jugadores), 4-2-1-3 aliada, rotaciones rivales y reinicio tras gol.
* `tests/test_football_ai.gd` — Velocidades moderadas de NPCs, `separation_radius` y posicionamiento de porteros.
* `tests/test_ai_attack_defend_zones.gd` — Presión progresiva, coberturas goal-side, desmarques e intercepciones por zonas.
* `tests/test_football11_rules_referee_and_trees.gd` — Árbitro con cono de visión, banda, córner, saque de meta, offside, penal y árboles tácticos.
* `tests/test_new_rules_and_visuals.gd` — Visión arbitral, saques por LB/RB, compactación/amplitud táctica y modo `pitch_brawl`.
* `tests/test_ball_3d_physics.gd` — Eje Y desbloqueado, arco parabólico, sombra, anti-levitación y recuperación fuera de límites.
* `tests/test_dribble_and_knock_on.gd` — Dribbling, giros de 180°, autopase largo y botón L sin imán.
* `tests/test_freeze_and_assisted_pass.gd` — Congelamiento de IA con tecla `F`, pases asistidos/manuales y desmarque.
* `tests/test_pass_reception_and_fury_balance.gd` — Recepción limpia de pases y balance de carga de Furia.
* `tests/test_unified_stamina_and_brawl.gd` — Estamina unificada y transición a duelo superpuesto en cancha.
* `tests/test_referee_cards_and_league_cycle.gd` — Tarjeta Amarilla/Roja en duelos, guardado de liga y escalado por jornada.
* `tests/test_fight_arena_load.gd` — Combate arcade de 6 golpes, escalado RPG, *Gekitotsu Breaker* y *Gekitotsu Shot*.
* `tests/test_game_settings.gd` — Esquemas FIFA/PES, detección automática PS4/PS5/Xbox, foco de mando y `SettingsOverlay`.
* `tests/test_settings_menu.gd` — Modal de configuración y persistencia de controles, volumen y pantalla completa.
* `tests/test_menu_navigation_and_options.gd` — Navegación de menús principales y opciones.
* `tests/test_academy_logos.gd` — Escudos de canteras en `SELECT_ACADEMY` y limpieza en otras fases.
* `tests/test_admin_story_jump.gd` — Panel admin (`F12`), saltos a las 9 fases y 8 finales.
* `tests/test_balanced_story_tree.gd` — Motor de balanceo narrativo DeSiGNAR y visor en vivo.
* `tests/test_hub_shop_rpg_and_post_fight_advance.gd` — Hub limpio, tienda de mejoras, ficha RPG y avance post-pelea.
* `tests/test_story_cinematic_transitions.gd` — Viñetas cinematográficas y transiciones visuales.
* `tests/test_story_endings.gd` — Evaluación y disparo de los 8 finales del árbol narrativo.
* `tests/test_training_and_career_flow.gd` — Modo entrenamiento y flujo completo de carrera.

</details>
