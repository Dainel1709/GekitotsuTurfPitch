cmake_minimum_required(VERSION 3.20)
project(GekitotsuTurfPitch LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# Directorios de inclusión
include_directories(
    src
    src/core
    src/designar
    src/story
    src/physics
)

# Búsqueda de fuentes
file(GLOB_RECURSE SOURCES
    src/*.cpp
    src/*.hpp
    src/*.h
)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE "release")
endif()
string(TOLOWER "${CMAKE_BUILD_TYPE}" BUILD_TYPE_LOWER)

# Definición de la biblioteca compartida para GDExtension
add_library(gekitotsu SHARED ${SOURCES})

# Configuración específica según plataforma
if(WIN32)
    set_target_properties(gekitotsu PROPERTIES
        PREFIX "lib"
        OUTPUT_NAME "gekitotsu.windows.${BUILD_TYPE_LOWER}.x86_64"
        RUNTIME_OUTPUT_DIRECTORY "${CMAKE_SOURCE_DIR}/bin"
    )
elseif(APPLE)
    set_target_properties(gekitotsu PROPERTIES
        PREFIX "lib"
        OUTPUT_NAME "gekitotsu.macos.${BUILD_TYPE_LOWER}.universal"
        LIBRARY_OUTPUT_DIRECTORY "${CMAKE_SOURCE_DIR}/bin"
    )
elseif(UNIX)
    set_target_properties(gekitotsu PROPERTIES
        PREFIX "lib"
        OUTPUT_NAME "gekitotsu.linux.${BUILD_TYPE_LOWER}.x86_64"
        LIBRARY_OUTPUT_DIRECTORY "${CMAKE_SOURCE_DIR}/bin"
    )
endif()

# Tests unitarios nativos en C++ (CTest)
option(BUILD_TESTING "Compilar tests unitarios en C++" ON)
if(BUILD_TESTING)
    enable_testing()

    add_executable(test_ball_physics
        tests/test_ball_physics.cpp
        src/core/ball_mechanics.cpp
        src/core/football_mechanics.cpp
        src/story/designar_story_tree.cpp
        src/story/gekitotsu_story_manager.cpp
    )
    add_test(NAME test_ball_physics COMMAND test_ball_physics)

    add_executable(test_combat_mechanics
        tests/test_combat_mechanics.cpp
        src/physics/combat/combat_mechanics.cpp
        src/story/designar_story_tree.cpp
        src/story/gekitotsu_story_manager.cpp
    )
    add_test(NAME test_combat_mechanics COMMAND test_combat_mechanics)

    add_executable(test_goal_and_score
        tests/test_goal_and_score.cpp
        src/core/ball_mechanics.cpp
        src/core/football_mechanics.cpp
        src/story/designar_story_tree.cpp
        src/story/gekitotsu_story_manager.cpp
    )
    add_test(NAME test_goal_and_score COMMAND test_goal_and_score)
endif()
