cmake_minimum_required(VERSION 3.10)
project(nitro_zxing_library VERSION 0.0.3 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# ── Optimization guard ───────────────────────────────────────────────────────
# The Android Gradle Plugin passes the VARIANT name (e.g. "profile") as
# CMAKE_BUILD_TYPE. CMake only defines per-config flags for
# Debug/Release/RelWithDebInfo/MinSizeRel — an unknown config has EMPTY flag
# sets, so every native source silently compiles at -O0. Flutter's release
# variant maps to RELEASE and is unaffected, but profile builds shipped
# unoptimized native code. Give any non-standard config Release-grade flags.
string(TOUPPER "${CMAKE_BUILD_TYPE}" _NITRO_CFG)
if(NOT "${_NITRO_CFG}" MATCHES "^(DEBUG|RELEASE|RELWITHDEBINFO|MINSIZEREL|)$")
  set(CMAKE_C_FLAGS_${_NITRO_CFG} "-O2 -DNDEBUG")
  set(CMAKE_CXX_FLAGS_${_NITRO_CFG} "-O2 -DNDEBUG")
endif()

set(NITRO_NATIVE "${CMAKE_CURRENT_SOURCE_DIR}/native")
# NITRO_LINK_SPEC_CHECKSUM 1f728a74a0bc613c
set(GENERATED_CPP "${CMAKE_CURRENT_SOURCE_DIR}/../lib/src/generated/cpp")

# zxing-cpp readers + legacy writers (OLD: no libzint), as a static archive
# linked into the plugin.
set(ZXING_READERS ON CACHE BOOL "" FORCE)
set(ZXING_WRITERS OLD CACHE STRING "" FORCE)
set(ZXING_C_API OFF CACHE BOOL "" FORCE)
set(BUILD_SHARED_LIBS OFF)
# Export only the nitro bridge (NITRO_EXPORT = visibility default): zxing and
# stb stay private, so another copy elsewhere in an app can't clash with them.
set(CMAKE_C_VISIBILITY_PRESET hidden)
set(CMAKE_CXX_VISIBILITY_PRESET hidden)
set(CMAKE_VISIBILITY_INLINES_HIDDEN ON)

# ── Size ─────────────────────────────────────────────────────────────────────
# Link-time optimisation: with only the bridge exported, the linker can drop
# and merge whatever of zxing-cpp and stb nothing reaches. Set before the
# zxing-cpp target is created so it applies there too.
if(NOT "${_NITRO_CFG}" STREQUAL "DEBUG")
  include(CheckIPOSupported)
  check_ipo_supported(RESULT _NITRO_IPO OUTPUT _NITRO_IPO_LOG)
  if(_NITRO_IPO)
    set(CMAKE_INTERPROCEDURAL_OPTIMIZATION ON)
  endif()
endif()
if(NOT MSVC AND NOT APPLE)
  add_compile_options(-ffunction-sections -fdata-sections) # for --gc-sections
endif()

add_subdirectory("${CMAKE_CURRENT_SOURCE_DIR}/zxing-cpp/core" "${CMAKE_BINARY_DIR}/zxing-cpp" EXCLUDE_FROM_ALL)

add_library(nitro_zxing SHARED
  "nitro_zxing.cpp"
  "${CMAKE_CURRENT_SOURCE_DIR}/../lib/src/generated/cpp/nitro_zxing.bridge.g.cpp"
  "dart_api_dl.c"
)
target_compile_definitions(nitro_zxing PUBLIC DART_SHARED_LIB)
if(DEFINED NITRO_IMPL_SRC_nitro_zxing)
  target_sources(nitro_zxing PRIVATE "${NITRO_IMPL_SRC_nitro_zxing}")
else()
  target_sources(nitro_zxing PRIVATE "HybridNitroZxing.cpp")
endif()

target_include_directories(nitro_zxing PRIVATE
  "${CMAKE_CURRENT_SOURCE_DIR}"
  "${GENERATED_CPP}"
  "${NITRO_NATIVE}"
)

target_link_libraries(nitro_zxing PRIVATE ZXing::ZXing)

if(ANDROID)
  target_link_libraries(nitro_zxing PRIVATE android log)
  target_link_options(nitro_zxing PRIVATE "-Wl,-z,max-page-size=16384")
endif()

# ── Size, continued ──────────────────────────────────────────────────────────
if(APPLE)
  target_link_options(nitro_zxing PRIVATE "-Wl,-dead_strip")
elseif(NOT MSVC)
  # --exclude-libs: don't re-export static libraries' symbols. On Android that
  # is the whole static libc++ (1,200+ symbols), which --gc-sections then
  # trims to what zxing-cpp actually uses.
  target_link_options(nitro_zxing PRIVATE "-Wl,--gc-sections" "-Wl,--exclude-libs,ALL")
  if(ANDROID) # lld: fold identical functions
    target_link_options(nitro_zxing PRIVATE "-Wl,--icf=all")
  endif()
endif()
