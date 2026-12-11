# ==============================================================================
# Makefile para Gekitotsu Turf Pitch (GDExtension C++17)
# Compatible con Windows (MinGW/MSYS2/Clang) y macOS (Apple Clang/LLVM)
# ==============================================================================

# Nombre del módulo
TARGET_NAME := libgekitotsu

# Detección del Sistema Operativo
ifeq ($(OS),Windows_NT)
    PLATFORM := windows
    TARGET_EXT := .dll
    BIN_TARGET := bin/$(TARGET_NAME).windows.release.x86_64$(TARGET_EXT)
    BIN_TARGET_DEBUG := bin/$(TARGET_NAME).windows.debug.x86_64$(TARGET_EXT)
    CXX ?= g++
    SHARED_FLAGS := -shared -Wl,--out-implib,bin/$(TARGET_NAME).a
    MKDIR_P = if not exist $(subst /,\,$(1)) mkdir $(subst /,\,$(1))
    RM = del /Q /F
else
    UNAME_S := $(shell uname -s)
    ifeq ($(UNAME_S),Darwin)
        PLATFORM := macos
        TARGET_EXT := .dylib
        BIN_TARGET := bin/$(TARGET_NAME).macos.release.universal$(TARGET_EXT)
        BIN_TARGET_DEBUG := bin/$(TARGET_NAME).macos.debug.universal$(TARGET_EXT)
        CXX ?= clang++
        SHARED_FLAGS := -dynamiclib -undefined dynamic_lookup
        MKDIR_P = mkdir -p $(1)
        RM = rm -f
    else
        PLATFORM := linux
        TARGET_EXT := .so
        BIN_TARGET := bin/$(TARGET_NAME).linux.release.x86_64$(TARGET_EXT)
        BIN_TARGET_DEBUG := bin/$(TARGET_NAME).linux.debug.x86_64$(TARGET_EXT)
        CXX ?= g++
        SHARED_FLAGS := -shared
        MKDIR_P = mkdir -p $(1)
        RM = rm -f
    endif
endif

# Banderas de compilación C++17
CXXFLAGS := -std=c++17 -fPIC -Wall -Wextra -Wno-unused-parameter
INCLUDES := -Isrc -Isrc/core -Isrc/designar -Isrc/story -Isrc/physics

# Rutas de salida para objetos
BUILD_DIR := build/$(PLATFORM)
SOURCES := $(wildcard src/*.cpp) \
           $(wildcard src/core/*.cpp) \
           $(wildcard src/designar/*.cpp) \
           $(wildcard src/story/*.cpp) \
           $(wildcard src/physics/**/*.cpp)

OBJECTS := $(patsubst src/%.cpp, $(BUILD_DIR)/%.o, $(SOURCES))

.PHONY: all release debug run editor test test-cpp clean info

# Ejecutable de Godot 3.6 (se puede sobreescribir con: make run GODOT="C:\ruta\godot.exe")
GODOT ?=
SCENE ?=

all: release

release: CXXFLAGS += -O3 -DNDEBUG
release: $(BIN_TARGET)

debug: CXXFLAGS += -g -O0 -DDEBUG_ENABLED
debug: $(BIN_TARGET_DEBUG)

$(BIN_TARGET): $(OBJECTS)
	@$(call MKDIR_P,bin)
	$(CXX) $(SHARED_FLAGS) -o $@ $(OBJECTS)
	@echo "==> Binario compilado exitosamente: $@"

$(BIN_TARGET_DEBUG): $(OBJECTS)
	@$(call MKDIR_P,bin)
	$(CXX) $(SHARED_FLAGS) -o $@ $(OBJECTS)
	@echo "==> Binario Debug compilado exitosamente: $@"

$(BUILD_DIR)/%.o: src/%.cpp
	@$(call MKDIR_P,$(dir $@))
	$(CXX) $(CXXFLAGS) $(INCLUDES) -c $< -o $@

TEST_BIN_DIR := $(BUILD_DIR)/tests
ifeq ($(OS),Windows_NT)
    EXE_EXT := .exe
else
    EXE_EXT :=
endif

test-cpp:
	@$(call MKDIR_P,$(TEST_BIN_DIR))
	$(CXX) $(CXXFLAGS) $(INCLUDES) tests/test_ball_physics.cpp src/core/ball_mechanics.cpp src/core/football_mechanics.cpp src/story/designar_story_tree.cpp src/story/gekitotsu_story_manager.cpp -o $(TEST_BIN_DIR)/test_ball_physics$(EXE_EXT)
	$(CXX) $(CXXFLAGS) $(INCLUDES) tests/test_combat_mechanics.cpp src/physics/combat/combat_mechanics.cpp src/story/designar_story_tree.cpp src/story/gekitotsu_story_manager.cpp -o $(TEST_BIN_DIR)/test_combat_mechanics$(EXE_EXT)
	$(CXX) $(CXXFLAGS) $(INCLUDES) tests/test_goal_and_score.cpp src/core/ball_mechanics.cpp src/core/football_mechanics.cpp src/story/designar_story_tree.cpp src/story/gekitotsu_story_manager.cpp -o $(TEST_BIN_DIR)/test_goal_and_score$(EXE_EXT)
	$(TEST_BIN_DIR)/test_ball_physics$(EXE_EXT)
	$(TEST_BIN_DIR)/test_combat_mechanics$(EXE_EXT)
	$(TEST_BIN_DIR)/test_goal_and_score$(EXE_EXT)

ifeq ($(OS),Windows_NT)
run:
	@powershell -NoProfile -ExecutionPolicy Bypass -Command "$$g = '$(GODOT)'; if (-not $$g) { $$g = $$env:GODOT_PATH }; if (-not $$g) { $$cmd = Get-Command godot,godot3,Godot_v3.6-stable_win64.exe -ErrorAction SilentlyContinue | Select-Object -First 1; if ($$cmd) { $$g = $$cmd.Source } }; if (-not $$g) { foreach ($$c in @(\"$$env:USERPROFILE\Documents\Godot_v3.6-stable_win64.exe\Godot_v3.6-stable_win64.exe\", \"$$env:USERPROFILE\Documents\Godot_v3.6-stable_win64.exe\", 'C:\Program Files\Godot\Godot_v3.6-stable_win64.exe')) { if (Test-Path $$c -PathType Leaf) { $$g = $$c; break } } }; if (-not $$g -or -not (Test-Path $$g -PathType Leaf)) { Write-Error 'No se encontro Godot 3.6. Usa: make run GODOT=\"C:\ruta\Godot_v3.6-stable_win64.exe\"'; exit 1 }; $$argsList = @('--path', '.'); if ('$(SCENE)') { $$argsList += '$(SCENE)' }; & $$g @argsList"

editor:
	@powershell -NoProfile -ExecutionPolicy Bypass -Command "$$g = '$(GODOT)'; if (-not $$g) { $$g = $$env:GODOT_PATH }; if (-not $$g) { $$cmd = Get-Command godot,godot3,Godot_v3.6-stable_win64.exe -ErrorAction SilentlyContinue | Select-Object -First 1; if ($$cmd) { $$g = $$cmd.Source } }; if (-not $$g) { foreach ($$c in @(\"$$env:USERPROFILE\Documents\Godot_v3.6-stable_win64.exe\Godot_v3.6-stable_win64.exe\", \"$$env:USERPROFILE\Documents\Godot_v3.6-stable_win64.exe\", 'C:\Program Files\Godot\Godot_v3.6-stable_win64.exe')) { if (Test-Path $$c -PathType Leaf) { $$g = $$c; break } } }; if (-not $$g -or -not (Test-Path $$g -PathType Leaf)) { Write-Error 'No se encontro Godot 3.6. Usa: make editor GODOT=\"C:\ruta\Godot_v3.6-stable_win64.exe\"'; exit 1 }; & $$g --editor --path ."

test:
	@powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_tests.ps1 $(if $(GODOT),-GodotPath "$(GODOT)",)
else
GODOT_BIN := $(if $(GODOT),$(GODOT),godot)

run:
	$(GODOT_BIN) --path . $(SCENE)

editor:
	$(GODOT_BIN) --editor --path .

test: test-cpp
	@for t in tests/*.gd; do echo "=== $$t ==="; $(GODOT_BIN) --no-window --quit --path . -s "$$t" || exit 1; done
endif

clean:
	@echo "Limpiando artefactos de compilación..."
	-$(RM) $(subst /,\,$(BUILD_DIR))\*.o 2>nul || true
	-$(RM) $(subst /,\,$(BIN_TARGET)) 2>nul || true
	-$(RM) $(subst /,\,$(BIN_TARGET_DEBUG)) 2>nul || true

info:
	@echo "Plataforma detectada : $(PLATFORM)"
	@echo "Compilador CXX       : $(CXX)"
	@echo "Destino Release      : $(BIN_TARGET)"
	@echo "Destino Debug        : $(BIN_TARGET_DEBUG)"
