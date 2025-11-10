#!/bin/bash
#
# Cartographer Android - Cartographer编译脚本
# 功能: 编译Cartographer库为Android .so
#

set -e

# 加载环境变量
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/setup_environment.sh"

echo_info "========================================"
echo_info "  编译 Cartographer for Android"
echo_info "========================================"
echo ""

CARTOGRAPHER_SRC="$CARTOGRAPHER_ANDROID_ROOT/cartographer"
CARTOGRAPHER_BUILD="$CARTOGRAPHER_SRC/build-android"
CARTOGRAPHER_INSTALL="$CARTOGRAPHER_ANDROID_ROOT/cartographer-android/libs/$ANDROID_ABI"

# 检查依赖是否已编译
echo_info "检查依赖库..."
REQUIRED_DEPS=("eigen" "lua" "protobuf" "glog" "ceres" "boost")
MISSING_DEPS=()

for dep in "${REQUIRED_DEPS[@]}"; do
    if [ ! -d "$INSTALL_DIR/$dep" ]; then
        MISSING_DEPS+=("$dep")
    fi
done

if [ ${#MISSING_DEPS[@]} -ne 0 ]; then
    echo_error "缺少以下依赖: ${MISSING_DEPS[*]}"
    echo_info "请先运行: ./scripts/build_dependencies.sh"
    exit 1
fi

echo_info "所有依赖已就绪!"

# 克隆Cartographer源码
if [ ! -d "$CARTOGRAPHER_SRC" ]; then
    echo_info "克隆 Cartographer 源码..."
    cd "$CARTOGRAPHER_ANDROID_ROOT"
    git clone https://github.com/cartographer-project/cartographer.git
    cd cartographer
    git checkout 1.0.0
else
    echo_info "Cartographer 源码已存在"
fi

cd "$CARTOGRAPHER_SRC"

# 创建Android适配补丁
echo_info "应用 Android 适配..."

# 备份原始CMakeLists.txt
if [ ! -f "CMakeLists.txt.original" ]; then
    cp CMakeLists.txt CMakeLists.txt.original
fi

# 修改顶层CMakeLists.txt
cat > CMakeLists.txt << 'CMAKEEOF'
cmake_minimum_required(VERSION 3.18)

project(cartographer)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Android特定配置
if(ANDROID)
    message(STATUS "Building for Android: ${ANDROID_ABI}")

    # 编译选项
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -frtti -fexceptions -fPIC")
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -DGOOGLE_PROTOBUF_NO_RTTI")

    # 链接选项
    set(CMAKE_SHARED_LINKER_FLAGS "${CMAKE_SHARED_LINKER_FLAGS} -llog -landroid")

    # 禁用不支持的功能
    set(BUILD_GRPC OFF CACHE BOOL "Disable gRPC" FORCE)
    set(BUILD_PROMETHEUS OFF CACHE BOOL "Disable Prometheus" FORCE)

    # 使用Android日志
    add_definitions(-DGOOGLE_STRIP_LOG=0)
endif()

# 查找依赖
set(CMAKE_PREFIX_PATH "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/install")

# Eigen3
find_path(EIGEN3_INCLUDE_DIR
    NAMES Eigen/Core
    PATHS ${CMAKE_PREFIX_PATH}/eigen/include/eigen3
    NO_DEFAULT_PATH
)
if(EIGEN3_INCLUDE_DIR)
    message(STATUS "Found Eigen3: ${EIGEN3_INCLUDE_DIR}")
else()
    message(FATAL_ERROR "Eigen3 not found")
endif()

# Protobuf
find_library(PROTOBUF_LIBRARY
    NAMES protobuf libprotobuf
    PATHS ${CMAKE_PREFIX_PATH}/protobuf/lib
    NO_DEFAULT_PATH
)
find_path(PROTOBUF_INCLUDE_DIR
    NAMES google/protobuf/message.h
    PATHS ${CMAKE_PREFIX_PATH}/protobuf/include
    NO_DEFAULT_PATH
)
find_program(PROTOBUF_PROTOC_EXECUTABLE
    NAMES protoc
    PATHS ${CMAKE_PREFIX_PATH}/protobuf-host/bin
    NO_DEFAULT_PATH
)

if(PROTOBUF_LIBRARY AND PROTOBUF_INCLUDE_DIR AND PROTOBUF_PROTOC_EXECUTABLE)
    message(STATUS "Found Protobuf: ${PROTOBUF_LIBRARY}")
    message(STATUS "Found protoc: ${PROTOBUF_PROTOC_EXECUTABLE}")
else()
    message(FATAL_ERROR "Protobuf not found")
endif()

# glog
find_library(GLOG_LIBRARY
    NAMES glog libglog
    PATHS ${CMAKE_PREFIX_PATH}/glog/lib
    NO_DEFAULT_PATH
)
find_path(GLOG_INCLUDE_DIR
    NAMES glog/logging.h
    PATHS ${CMAKE_PREFIX_PATH}/glog/include
    NO_DEFAULT_PATH
)

# Ceres
find_package(Ceres REQUIRED
    PATHS ${CMAKE_PREFIX_PATH}/ceres/lib/cmake/Ceres
    NO_DEFAULT_PATH
)

# Lua
find_library(LUA_LIBRARIES
    NAMES lua liblua
    PATHS ${CMAKE_PREFIX_PATH}/lua/lib
    NO_DEFAULT_PATH
)
find_path(LUA_INCLUDE_DIR
    NAMES lua.h
    PATHS ${CMAKE_PREFIX_PATH}/lua/include
    NO_DEFAULT_PATH
)

# Boost
set(BOOST_ROOT ${CMAKE_PREFIX_PATH}/boost)
find_package(Boost REQUIRED COMPONENTS iostreams)

# 添加Cartographer子目录
add_subdirectory(cartographer)

CMAKEEOF

# 修改 cartographer/cartographer/CMakeLists.txt (如果需要)
echo_info "准备编译..."

# 创建构建目录
rm -rf "$CARTOGRAPHER_BUILD"
mkdir -p "$CARTOGRAPHER_BUILD"
cd "$CARTOGRAPHER_BUILD"

# 配置CMake
echo_info "配置 CMake..."
cmake .. \
    -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$ANDROID_ABI" \
    -DANDROID_PLATFORM="$ANDROID_PLATFORM" \
    -DCMAKE_BUILD_TYPE=Release \
    -DANDROID_STL=c++_shared \
    -DBUILD_GRPC=OFF \
    -DCMAKE_PREFIX_PATH="$INSTALL_DIR/eigen;$INSTALL_DIR/protobuf;$INSTALL_DIR/glog;$INSTALL_DIR/ceres;$INSTALL_DIR/boost" \
    -DCMAKE_INSTALL_PREFIX="$CARTOGRAPHER_INSTALL" \
    -DCMAKE_FIND_ROOT_PATH="$INSTALL_DIR"

# 编译
echo_info "开始编译 (使用 $NUM_JOBS 个并行任务)..."
cmake --build . --config Release --parallel $NUM_JOBS

# 安装
echo_info "安装到 $CARTOGRAPHER_INSTALL..."
cmake --build . --target install

echo ""
echo_info "========================================"
echo_info "  Cartographer 编译成功!"
echo_info "========================================"
echo ""
echo_info "安装位置: $CARTOGRAPHER_INSTALL"
echo_info "库文件:"
find "$CARTOGRAPHER_INSTALL" -name "*.so" -o -name "*.a" | while read file; do
    SIZE=$(du -h "$file" | cut -f1)
    echo_info "  - $(basename $file) ($SIZE)"
done
