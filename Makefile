# ==============================================================================
# Makefile para Gekitotsu Turf Pitch (Godot 3.6 LTS + C++17 GDExtension)
# Compatible con Windows (MinGW/MSYS2/PowerShell), Linux (GCC/Clang) y macOS (Apple Clang)
# ==============================================================================

TARGET_NAME := libgekitotsu

# Detección del Sistema Operativo
ifeq ($(OS),Windows_NT)
    PLATFORM := windows
    TARGET_EXT := .dll
    EXE_EXT := .exe
    BIN_TARGET := bin/$(TARGET_NAME).windows.release.x86_64$(TARGET_EXT)
    BIN_TARGET_DEBUG := bin/$(TARGET_NAME).windows.debug.x86_64$(TARGET_EXT)
    CXX ?= g++
    SHARED_FLAGS := -shared -Wl,--out-implib,bin/$(TARGET_NAME).a
    MKDIR_P = if not exist "$(subst /,\,$(patsubst %/,%,$(1)))" mkdir "$(subst /,\,$(patsubst %/,%,$(1)))"
else
    UNAME_S := $(shell uname -s)
    EXE_EXT :=
    ifeq ($(UNAME_S),Darwin)
        PLATFORM := macos
        TARGET_EXT := .dylib
        BIN_TARGET := bin/$(TARGET_NAME).macos.release.universal$(TARGET_EXT)
        BIN_TARGET_DEBUG := bin/$(TARGET_NAME).macos.debug.universal$(TARGET_EXT)
        CXX ?= clang++
        SHARED_FLAGS := -dynamiclib -undefined dynamic_lookup
        MKDIR_P = mkdir -p "$(1)"
    else
        PLATFORM := linux
        TARGET_EXT := .so
        BIN_TARGET := bin/$(TARGET_NAME).linux.release.x86_64$(TARGET_EXT)
        BIN_TARGET_DEBUG := bin/$(TARGET_NAME).linux.debug.x86_64$(TARGET_EXT)
        CXX ?= g++
        SHARED_FLAGS := -shared
        MKDIR_P = mkdir -p "$(1)"
    endif
endif

# Banderas de compilación C++17
CXXFLAGS := -std=c++17 -fPIC -Wall -Wextra -Wno-unused-parameter
INCLUDES := -Isrc -Isrc/core -Isrc/designar -Isrc/story -Isrc/physics

# Rutas de salida y fuentes (sin globbing '**' no estándar)
BUILD_DIR := build/$(PLATFORM)
TEST_BIN_DIR := $(BUILD_DIR)/tests
SOURCES := $(wildcard src/*.cpp) \
           $(wildcard src/core/*.cpp) \
           $(wildcard src/designar/*.cpp) \
           $(wildcard src/story/*.cpp) \
           $(wildcard src/physics/*.cpp) \
           $(wildcard src/physics/*/*.cpp)

OBJECTS := $(patsubst src/%.cpp, $(BUILD_DIR)/%.o, $(SOURCES))

# Ejecutable de Godot 3.6 (se puede sobreescribir con: make run GODOT="/ruta/a/godot")
GODOT ?=
SCENE ?=

.PHONY: all release debug run editor test test-cpp clean info help

all: release

release: CXXFLAGS += -O3 -DNDEBUG
release: $(BIN_TARGET)

debug: CXXFLAGS += -g -O0 -DDEBUG_ENABLED
debug: $(BIN_TARGET_DEBUG)

$(BIN_TARGET): $(OBJECTS)
	@$(call MKDIR_P,bin)
	$(CXX) $(SHARED_FLAGS) -o $@ $(OBJECTS)
	@echo "==> Binario Release compilado exitosamente: $@"

$(BIN_TARGET_DEBUG): $(OBJECTS)
	@$(call MKDIR_P,bin)
	$(CXX) $(SHARED_FLAGS) -o $@ $(OBJECTS)
	@echo "==> Binario Debug compilado exitosamente: $@"

$(BUILD_DIR)/%.o: src/%.cpp
	@$(call MKDIR_P,$(dir $@))
	$(CXX) $(CXXFLAGS) $(INCLUDES) -c $< -o $@

test-cpp:
	@$(call MKDIR_P,$(TEST_BIN_DIR))
	$(CXX) $(CXXFLAGS) $(INCLUDES) tests/test_ball_physics.cpp src/core/ball_mechanics.cpp src/core/football_mechanics.cpp src/story/designar_story_tree.cpp src/story/gekitotsu_story_manager.cpp -o $(TEST_BIN_DIR)/test_ball_physics$(EXE_EXT)
	$(CXX) $(CXXFLAGS) $(INCLUDES) tests/test_combat_mechanics.cpp src/physics/combat/combat_mechanics.cpp src/story/designar_story_tree.cpp src/story/gekitotsu_story_manager.cpp -o $(TEST_BIN_DIR)/test_combat_mechanics$(EXE_EXT)
	$(CXX) $(CXXFLAGS) $(INCLUDES) tests/test_goal_and_score.cpp src/core/ball_mechanics.cpp src/core/football_mechanics.cpp src/story/designar_story_tree.cpp src/story/gekitotsu_story_manager.cpp -o $(TEST_BIN_DIR)/test_goal_and_score$(EXE_EXT)
ifeq ($(OS),Windows_NT)
	$(subst /,\,$(TEST_BIN_DIR)\test_ball_physics$(EXE_EXT))
	$(subst /,\,$(TEST_BIN_DIR)\test_combat_mechanics$(EXE_EXT))
	$(subst /,\,$(TEST_BIN_DIR)\test_goal_and_score$(EXE_EXT))
else
	./$(TEST_BIN_DIR)/test_ball_physics$(EXE_EXT)
	./$(TEST_BIN_DIR)/test_combat_mechanics$(EXE_EXT)
	./$(TEST_BIN_DIR)/test_goal_and_score$(EXE_EXT)
endif

ifeq ($(OS),Windows_NT)
WIN_FIND_GODOT = $$g = '$(GODOT)'; if (-not $$g) { $$g = $$env:GODOT_PATH }; if (-not $$g) { $$cmd = Get-Command godot,godot3,Godot_v3.6-stable_win64.exe -ErrorAction SilentlyContinue | Select-Object -First 1; if ($$cmd) { $$g = $$cmd.Source } }; if (-not $$g) { foreach ($$c in @("$$env:USERPROFILE\Downloads\Godot_v3.6-stable_win64\Godot_v3.6-stable_win64.exe", "$$env:USERPROFILE\Documents\Godot_v3.6-stable_win64.exe\Godot_v3.6-stable_win64.exe", "$$env:USERPROFILE\Documents\Godot_v3.6-stable_win64.exe", 'C:\Program Files\Godot\Godot_v3.6-stable_win64.exe')) { if (Test-Path $$c -PathType Leaf) { $$g = $$c; break } } }; if (-not $$g -or -not (Test-Path $$g -PathType Leaf)) { Write-Error 'No se encontro Godot 3.6. Descargalo desde https://godotengine.org/download/3.x/ o usa: make run GODOT="C:\ruta\Godot_v3.6-stable_win64.exe"'; exit 1 }

run:
	@powershell -NoProfile -ExecutionPolicy Bypass -Command "$(WIN_FIND_GODOT); $$argsList = @('--path', '.'); if ('$(SCENE)') { $$argsList += '$(SCENE)' }; & $$g @argsList"

editor:
	@powershell -NoProfile -ExecutionPolicy Bypass -Command "$(WIN_FIND_GODOT); & $$g --editor --path ."

test:
	@powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_tests.ps1 $(if $(GODOT),-GodotPath "$(GODOT)",)

clean:
	@echo "Limpiando artefactos de compilacion (Windows)..."
	@powershell -NoProfile -Command "Remove-Item -Recurse -Force -ErrorAction SilentlyContinue 'build/windows', '$(BIN_TARGET)', '$(BIN_TARGET_DEBUG)'"
else
# Detección automática de Godot 3.6 en Linux y macOS
UNIX_FIND_GODOT = G="$(GODOT)"; \
	if [ -z "$$G" ] && [ -n "$$GODOT_PATH" ]; then G="$$GODOT_PATH"; fi; \
	if [ -z "$$G" ]; then \
		for cand in godot3 godot godot3.6 \
			"/Applications/Godot.app/Contents/MacOS/Godot" \
			"/Applications/Godot_v3.6.app/Contents/MacOS/Godot" \
			"$$HOME/Applications/Godot.app/Contents/MacOS/Godot" \
			"$$HOME/Downloads/Godot_v3.6-stable_x11.64" \
			"/usr/local/bin/godot" "/opt/homebrew/bin/godot"; do \
			if command -v "$$cand" >/dev/null 2>&1; then G="$$(command -v "$$cand")"; break; \
			elif [ -x "$$cand" ]; then G="$$cand"; break; fi; \
		done; \
	fi; \
	if [ -z "$$G" ]; then \
		echo "[ERROR] No se encontro Godot 3.6. Descargalo desde https://godotengine.org/download/3.x/ o usa: make run GODOT=/ruta/a/godot"; \
		exit 1; \
	fi

run:
	@sh -c '$(UNIX_FIND_GODOT); echo "Usando Godot: $$G"; "$$G" --path . $(SCENE)'

editor:
	@sh -c '$(UNIX_FIND_GODOT); echo "Abriendo Editor con: $$G"; "$$G" --editor --path .'

test: test-cpp
	@sh -c '$(UNIX_FIND_GODOT); \
		echo ""; echo "--- 2. Tests Headless GDScript (Godot 3.6) ---"; \
		echo "Usando Godot: $$G"; \
		passed=0; failed=0; \
		for t in tests/*.gd; do \
			err_file="$$(mktemp)"; \
			"$$G" --no-window --quit --path . -s "$$t" >/dev/null 2>"$$err_file"; \
			rc=$$?; \
			if [ $$rc -ne 0 ] || grep -Eq "SCRIPT ERROR:|Assertion failed|Can'\''t load the script" "$$err_file"; then \
				printf "  [FAIL] %s (exit %d)\n" "$$t" "$$rc"; \
				grep -E "ERROR:|SCRIPT ERROR:|Assertion" "$$err_file" | head -n 5; \
				failed=$$((failed + 1)); \
			else \
				printf "  [PASS] %s\n" "$$t"; \
				passed=$$((passed + 1)); \
			fi; \
			rm -f "$$err_file"; \
		done; \
		echo "=========================================================="; \
		printf "  RESUMEN GDSCRIPT: %d PASSED | %d FAILED\n" "$$passed" "$$failed"; \
		echo "=========================================================="; \
		[ "$$failed" -eq 0 ]'

clean:
	@echo "Limpiando artefactos de compilacion ($(PLATFORM))..."
	rm -rf "$(BUILD_DIR)" "$(BIN_TARGET)" "$(BIN_TARGET_DEBUG)"
endif

info:
	@echo "Plataforma detectada : $(PLATFORM)"
	@echo "Compilador CXX       : $(CXX)"
	@echo "Destino Release      : $(BIN_TARGET)"
	@echo "Destino Debug        : $(BIN_TARGET_DEBUG)"
	@echo "Fuentes C++          : $(words $(SOURCES)) archivos"

help:
	@echo "Gekitotsu Turf Pitch - Comandos disponibles (Windows / Linux / macOS):"
	@echo "  make run [SCENE=...] [GODOT=...]   Ejecutar el juego en Godot 3.6"
	@echo "  make editor [GODOT=...]            Abrir el proyecto en el Editor de Godot 3.6"
	@echo "  make test [GODOT=...]              Ejecutar suite completa (C++17 + Godot headless)"
	@echo "  make test-cpp                      Compilar y ejecutar solo los tests C++17"
	@echo "  make release (o make)              Compilar biblioteca nativa C++17 Release"
	@echo "  make debug                         Compilar biblioteca nativa C++17 Debug"
	@echo "  make clean                         Limpiar artefactos de compilacion"
	@echo "  make info                          Mostrar plataforma y rutas detectadas"
