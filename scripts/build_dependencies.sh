#!/bin/bash
#
# Cartographer Android - 依赖库编译脚本
# 功能: 自动编译所有第三方依赖库
#

set -e

# 加载环境变量
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/setup_environment.sh"

cd "$BUILD_DIR"

echo_info "========================================"
echo_info "  开始编译依赖库"
echo_info "========================================"
echo ""

# CMake通用参数
CMAKE_ANDROID_ARGS=(
    -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake"
    -DANDROID_ABI="$ANDROID_ABI"
    -DANDROID_PLATFORM="$ANDROID_PLATFORM"
    -DCMAKE_BUILD_TYPE=Release
    -DANDROID_STL=c++_shared
)

#==============================================================================
# 1. 编译 Eigen3 (仅头文件库)
#==============================================================================
echo_info "[1/6] 编译 Eigen3..."

if [ ! -d "$INSTALL_DIR/eigen" ]; then
    cd "$BUILD_DIR"

    if [ ! -d "eigen" ]; then
        echo_info "克隆 Eigen..."
        git clone --depth 1 --branch 3.4.0 https://gitlab.com/libeigen/eigen.git
    fi

    cd eigen
    rm -rf build-android
    mkdir -p build-android && cd build-android

    cmake .. \
        "${CMAKE_ANDROID_ARGS[@]}" \
        -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR/eigen" \
        -DBUILD_TESTING=OFF

    make install -j$NUM_JOBS
    echo_info "Eigen3 编译完成!"
else
    echo_info "Eigen3 已存在，跳过"
fi

#==============================================================================
# 2. 编译 Lua 5.2.4
#==============================================================================
echo_info "[2/6] 编译 Lua..."

if [ ! -d "$INSTALL_DIR/lua" ]; then
    cd "$BUILD_DIR"

    if [ ! -f "lua-5.2.4.tar.gz" ]; then
        echo_info "下载 Lua..."
        wget https://www.lua.org/ftp/lua-5.2.4.tar.gz
    fi

    tar -xzf lua-5.2.4.tar.gz
    cd lua-5.2.4

    # 创建Android Makefile
    cat > Makefile.android << 'EOF'
NDK_ROOT := $(ANDROID_NDK_HOME)
TOOLCHAIN := $(NDK_ROOT)/toolchains/llvm/prebuilt/linux-x86_64
API := 34
TARGET := aarch64-linux-android
CC := $(TOOLCHAIN)/bin/$(TARGET)$(API)-clang
AR := $(TOOLCHAIN)/bin/llvm-ar
RANLIB := $(TOOLCHAIN)/bin/llvm-ranlib

CFLAGS := -O2 -Wall -DLUA_USE_POSIX -DLUA_USE_DLOPEN -fPIC
LDFLAGS := -lm -ldl

CORE_O := lapi.o lcode.o lctype.o ldebug.o ldo.o ldump.o lfunc.o lgc.o llex.o \
          lmem.o lobject.o lopcodes.o lparser.o lstate.o lstring.o ltable.o \
          ltm.o lundump.o lvm.o lzio.o
LIB_O := lauxlib.o lbaselib.o lbitlib.o lcorolib.o ldblib.o liolib.o \
         lmathlib.o loslib.o lstrlib.o ltablib.o loadlib.o linit.o

all: liblua.a

liblua.a: $(CORE_O) $(LIB_O)
	cd src && $(AR) rcs ../$@ $(CORE_O) $(LIB_O)
	$(RANLIB) $@

$(CORE_O) $(LIB_O): %.o: src/%.c
	$(CC) -c $(CFLAGS) -o $@ $<

clean:
	rm -f *.o liblua.a
EOF

    make -f Makefile.android clean
    make -f Makefile.android -j$NUM_JOBS

    mkdir -p "$INSTALL_DIR/lua/lib" "$INSTALL_DIR/lua/include"
    cp liblua.a "$INSTALL_DIR/lua/lib/"
    cp src/*.h "$INSTALL_DIR/lua/include/" 2>/dev/null || true
    cp src/*.hpp "$INSTALL_DIR/lua/include/" 2>/dev/null || true

    echo_info "Lua 编译完成!"
else
    echo_info "Lua 已存在，跳过"
fi

#==============================================================================
# 3. 编译 Protobuf
#==============================================================================
echo_info "[3/6] 编译 Protobuf..."

if [ ! -d "$INSTALL_DIR/protobuf" ]; then
    cd "$BUILD_DIR"

    if [ ! -d "protobuf" ]; then
        echo_info "克隆 Protobuf..."
        git clone --depth 1 --branch v21.12 https://github.com/protocolbuffers/protobuf.git
    fi

    cd protobuf

    # 先编译主机版本（用于protoc）
    echo_info "编译主机版 protoc..."
    rm -rf build-host
    mkdir -p build-host && cd build-host

    cmake ../cmake \
        -DCMAKE_BUILD_TYPE=Release \
        -Dprotobuf_BUILD_TESTS=OFF \
        -Dprotobuf_BUILD_EXAMPLES=OFF \
        -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR/protobuf-host"

    make -j$NUM_JOBS
    make install

    # 编译Android版本
    echo_info "编译Android版 libprotobuf..."
    cd ..
    rm -rf build-android
    mkdir -p build-android && cd build-android

    cmake ../cmake \
        "${CMAKE_ANDROID_ARGS[@]}" \
        -Dprotobuf_BUILD_TESTS=OFF \
        -Dprotobuf_BUILD_EXAMPLES=OFF \
        -Dprotobuf_BUILD_PROTOC_BINARIES=OFF \
        -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR/protobuf"

    make -j$NUM_JOBS
    make install

    echo_info "Protobuf 编译完成!"
else
    echo_info "Protobuf 已存在，跳过"
fi

#==============================================================================
# 4. 编译 glog
#==============================================================================
echo_info "[4/6] 编译 glog..."

if [ ! -d "$INSTALL_DIR/glog" ]; then
    cd "$BUILD_DIR"

    if [ ! -d "glog" ]; then
        echo_info "克隆 glog..."
        git clone --depth 1 --branch v0.6.0 https://github.com/google/glog.git
    fi

    cd glog
    rm -rf build-android
    mkdir -p build-android && cd build-android

    cmake .. \
        "${CMAKE_ANDROID_ARGS[@]}" \
        -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR/glog" \
        -DBUILD_TESTING=OFF \
        -DWITH_GFLAGS=OFF

    make -j$NUM_JOBS
    make install

    echo_info "glog 编译完成!"
else
    echo_info "glog 已存在，跳过"
fi

#==============================================================================
# 5. 编译 Ceres Solver
#==============================================================================
echo_info "[5/6] 编译 Ceres Solver..."

if [ ! -d "$INSTALL_DIR/ceres" ]; then
    cd "$BUILD_DIR"

    if [ ! -d "ceres-solver" ]; then
        echo_info "克隆 Ceres Solver..."
        git clone --depth 1 --branch 2.2.0 https://github.com/ceres-solver/ceres-solver.git
    fi

    cd ceres-solver
    rm -rf build-android
    mkdir -p build-android && cd build-android

    cmake .. \
        "${CMAKE_ANDROID_ARGS[@]}" \
        -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR/ceres" \
        -DBUILD_TESTING=OFF \
        -DBUILD_EXAMPLES=OFF \
        -DBUILD_BENCHMARKS=OFF \
        -DEIGEN_INCLUDE_DIR="$INSTALL_DIR/eigen/include/eigen3" \
        -DGLOG_INCLUDE_DIR="$INSTALL_DIR/glog/include" \
        -DGLOG_LIBRARY="$INSTALL_DIR/glog/lib/libglog.a"

    make -j$NUM_JOBS
    make install

    echo_info "Ceres Solver 编译完成!"
else
    echo_info "Ceres Solver 已存在，跳过"
fi

#==============================================================================
# 6. 编译 Boost (仅 iostreams)
#==============================================================================
echo_info "[6/6] 编译 Boost..."

if [ ! -d "$INSTALL_DIR/boost" ]; then
    cd "$BUILD_DIR"

    if [ ! -f "boost_1_82_0.tar.gz" ]; then
        echo_info "下载 Boost..."
        wget https://boostorg.jfrog.io/artifactory/main/release/1.82.0/source/boost_1_82_0.tar.gz
    fi

    tar -xzf boost_1_82_0.tar.gz
    cd boost_1_82_0

    # 配置工具链
    cat > user-config.jam << EOF
using clang : android
:
$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android34-clang++
:
<archiver>$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ar
<ranlib>$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ranlib
;
EOF

    ./bootstrap.sh
    ./b2 \
        toolset=clang-android \
        target-os=android \
        --with-iostreams \
        --with-system \
        --prefix="$INSTALL_DIR/boost" \
        link=static \
        variant=release \
        -j$NUM_JOBS \
        install

    echo_info "Boost 编译完成!"
else
    echo_info "Boost 已存在，跳过"
fi

echo ""
echo_info "========================================"
echo_info "  所有依赖库编译完成!"
echo_info "========================================"
echo ""
echo_info "已安装到: $INSTALL_DIR"
ls -lh "$INSTALL_DIR"
