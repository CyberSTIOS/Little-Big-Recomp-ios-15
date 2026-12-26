cmake_minimum_required(VERSION 3.20)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "build type" FORCE)
endif()

project(LittleBigRecomp C CXX)
set(CMAKE_C_STANDARD 17)
set(CMAKE_CXX_STANDARD 20)

if(APPLE)
    enable_language(OBJC OBJCXX)
endif()

set(PS3RECOMP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/ps3recomp")
add_subdirectory("${PS3RECOMP_DIR}" "${CMAKE_BINARY_DIR}/ps3recomp_sdk" EXCLUDE_FROM_ALL)

file(GLOB RECOMP_SOURCES "src/recomp/*.cpp")
file(GLOB GEN_SOURCES    "src/gen/*.cpp" "src/gen/*.c")
file(GLOB_RECURSE SPU_SOURCES "src/spu_gen/*.c")
if(SPU_SOURCES)
    list(APPEND SPU_SOURCES "${CMAKE_CURRENT_SOURCE_DIR}/ps3recomp/runtime/spu/spu_dispatch_mt.c")
endif()
file(GLOB PORT_SOURCES   "src/port/*.cpp" "src/port/*.c")
if(NOT RECOMP_SOURCES)
    message(FATAL_ERROR "src/recomp/ is empty -- run tools/relift.sh first")
endif()

set(RUNTIME_GLUE
    "${PS3RECOMP_DIR}/runtime/ppu/ppu_loader.cpp"
    "${PS3RECOMP_DIR}/runtime/ppu/ppu_hle.cpp"
    "${PS3RECOMP_DIR}/runtime/ppu/ppu_sysprx.cpp"
    "${PS3RECOMP_DIR}/runtime/ppu/ppu_fs.cpp"
)

if(IOS)
    add_executable(LittleBigRecomp MACOSX_BUNDLE
        "${CMAKE_CURRENT_SOURCE_DIR}/ios/main.mm"
        "${CMAKE_CURRENT_SOURCE_DIR}/ios/TouchControlsView.mm"
        ${RUNTIME_GLUE}
        ${PORT_SOURCES}
        ${GEN_SOURCES}
        ${SPU_SOURCES}
        ${RECOMP_SOURCES}
    )
    set_target_properties(LittleBigRecomp PROPERTIES
        MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/ios/Info.plist"
        XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED "NO"
        XCODE_ATTRIBUTE_DEAD_CODE_STRIPPING "YES"
    )
    target_link_libraries(LittleBigRecomp PRIVATE
        "-framework UIKit"
        "-framework UniformTypeIdentifiers"
        "-framework QuartzCore"
        "-framework Metal"
    )
    set_source_files_properties("${CMAKE_CURRENT_SOURCE_DIR}/ios/main.mm" "${CMAKE_CURRENT_SOURCE_DIR}/ios/TouchControlsView.mm" PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
else()
    add_executable(LittleBigRecomp
        "${PS3RECOMP_DIR}/runtime/ppu/tests/boot_main.cpp"
        ${RUNTIME_GLUE}
        ${PORT_SOURCES}
        ${GEN_SOURCES}
        ${SPU_SOURCES}
        ${RECOMP_SOURCES}
    )
endif()

target_include_directories(LittleBigRecomp PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/src/recomp"
    "${CMAKE_CURRENT_SOURCE_DIR}/ios"
    "${PS3RECOMP_DIR}/include"
    "${PS3RECOMP_DIR}/runtime/ppu"
    "${PS3RECOMP_DIR}/runtime/spu"
    "${PS3RECOMP_DIR}/runtime/memory"
    "${PS3RECOMP_DIR}/runtime/syscalls"
    "${PS3RECOMP_DIR}/runtime/platform"
    "${PS3RECOMP_DIR}/libs/video"
    "${PS3RECOMP_DIR}/libs/input"
)
target_link_libraries(LittleBigRecomp PRIVATE ps3recomp_runtime)
set_target_properties(LittleBigRecomp PROPERTIES LINKER_LANGUAGE CXX)

target_compile_options(LittleBigRecomp PRIVATE -fno-strict-aliasing -fwrapv -ffp-contract=off)
if(IOS)
    set_source_files_properties(${RECOMP_SOURCES} PROPERTIES COMPILE_OPTIONS "-w;-Os")
else()
    set_source_files_properties(${RECOMP_SOURCES} PROPERTIES COMPILE_OPTIONS "-w")
endif()

if(SPU_SOURCES)
    set_source_files_properties(${SPU_SOURCES} PROPERTIES
        INCLUDE_DIRECTORIES "${PS3RECOMP_DIR}/runtime/spu;${PS3RECOMP_DIR}/include"
        COMPILE_DEFINITIONS SPU_USE_DISPATCH_MT
        COMPILE_OPTIONS "-w;-O2")
endif()
