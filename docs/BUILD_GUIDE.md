# Cartographer Android 编译完整指南

本指南详细说明如何将Google Cartographer SLAM库编译到Android平台。

## 📋 前置要求

### 系统要求
- **操作系统**: Ubuntu 22.04 LTS (推荐) 或 macOS
- **磁盘空间**: 至少 20GB 可用空间
- **内存**: 至少 8GB RAM (推荐 16GB)

### 软件依赖
- Android Studio 2024.x 或更高版本
- Android NDK r27 (LTS)
- CMake 3.25+
- Python 3.8+
- Git

## 🛠️ 编译流程概览

```
步骤1: 环境准备
  ↓
步骤2: 克隆Cartographer源码
  ↓
步骤3: 编译依赖库 (Eigen, Ceres, Protobuf, Lua, Boost)
  ↓
步骤4: 修改Cartographer适配Android
  ↓
步骤5: 编译Cartographer为Android库
  ↓
步骤6: 创建JNI接口
  ↓
步骤7: 集成到Android应用
  ↓
步骤8: 测试验证
```

## 📦 步骤1: 环境准备

### 1.1 安装Android Studio和NDK

```bash
# 下载Android Studio
# https://developer.android.com/studio

# 通过Android Studio SDK Manager安装NDK r27
# 或使用命令行:
cd $ANDROID_HOME/cmdline-tools/latest/bin
./sdkmanager --install "ndk;27.0.12077973"

# 设置环境变量
export ANDROID_NDK_HOME=$ANDROID_HOME/ndk/27.0.12077973
export PATH=$ANDROID_NDK_HOME:$PATH

# 验证安装
echo $ANDROID_NDK_HOME
```

### 1.2 安装构建工具

```bash
# Ubuntu
sudo apt-get update
sudo apt-get install -y \
    build-essential \
    cmake \
    git \
    wget \
    unzip \
    python3 \
    python3-pip \
    ninja-build \
    pkg-config

# macOS
brew install cmake git wget python3 ninja pkg-config
```

### 1.3 克隆本项目

```bash
git clone https://github.com/yourusername/Cartographer-Android.git
cd Cartographer-Android
```

## 📦 步骤2: 自动化编译（推荐）

使用我们提供的自动化脚本一键编译所有组件：

```bash
# 赋予脚本执行权限
chmod +x scripts/*.sh

# 运行完整构建流程
./scripts/build_all.sh
```

这将自动完成：
- ✅ 下载Cartographer源码
- ✅ 编译所有依赖库 (arm64-v8a)
- ✅ 编译Cartographer
- ✅ 生成Android .so库

预计时间: **1-2小时** (取决于CPU性能)

## 🔧 步骤3: 手动编译（详细流程）

如果自动化脚本失败，或您想了解细节，请按以下步骤手动编译。

### 3.1 下载Cartographer源码

```bash
cd Cartographer-Android
git clone https://github.com/cartographer-project/cartographer.git
cd cartographer
git checkout 1.0.0  # 使用稳定版本
```

### 3.2 编译依赖库

#### 3.2.1 设置Android工具链

创建 `third_party/toolchains/android.toolchain.cmake`:

```cmake
set(CMAKE_SYSTEM_NAME Android)
set(CMAKE_SYSTEM_VERSION 34)
set(CMAKE_ANDROID_ARCH_ABI arm64-v8a)
set(CMAKE_ANDROID_NDK $ENV{ANDROID_NDK_HOME})
set(CMAKE_ANDROID_STL_TYPE c++_shared)
```

#### 3.2.2 编译Eigen3 (仅头文件库)

```bash
cd third_party/build
git clone https://gitlab.com/libeigen/eigen.git
cd eigen
git checkout 3.4.0

mkdir build-android && cd build-android
cmake .. \
  -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-34 \
  -DCMAKE_INSTALL_PREFIX=../../install/eigen \
  -DBUILD_TESTING=OFF

make install
```

#### 3.2.3 编译Lua 5.2.4

```bash
cd third_party/build
wget https://www.lua.org/ftp/lua-5.2.4.tar.gz
tar -xzf lua-5.2.4.tar.gz
cd lua-5.2.4

# 修改Makefile适配Android
cat > Makefile.android << 'EOF'
# Lua Android Makefile

# 工具链设置
NDK_ROOT := $(ANDROID_NDK_HOME)
TOOLCHAIN := $(NDK_ROOT)/toolchains/llvm/prebuilt/linux-x86_64
API := 34
TARGET := aarch64-linux-android
CC := $(TOOLCHAIN)/bin/$(TARGET)$(API)-clang
AR := $(TOOLCHAIN)/bin/llvm-ar

# 编译选项
CFLAGS := -O2 -Wall -DLUA_USE_POSIX -DLUA_USE_DLOPEN
LDFLAGS := -lm -ldl

# 源文件
CORE_O := lapi.o lcode.o lctype.o ldebug.o ldo.o ldump.o lfunc.o lgc.o llex.o \
          lmem.o lobject.o lopcodes.o lparser.o lstate.o lstring.o ltable.o \
          ltm.o lundump.o lvm.o lzio.o
LIB_O := lauxlib.o lbaselib.o lbitlib.o lcorolib.o ldblib.o liolib.o \
         lmathlib.o loslib.o lstrlib.o ltablib.o loadlib.o linit.o

all: liblua.a

liblua.a: $(CORE_O) $(LIB_O)
	$(AR) rcs $@ $^

%.o: %.c
	$(CC) -c $(CFLAGS) -o $@ $<

clean:
	rm -f *.o liblua.a
EOF

# 编译
make -f Makefile.android
mkdir -p ../../install/lua/lib ../../install/lua/include
cp liblua.a ../../install/lua/lib/
cp src/*.h ../../install/lua/include/
```

#### 3.2.4 编译Protobuf

```bash
cd third_party/build
git clone https://github.com/protocolbuffers/protobuf.git
cd protobuf
git checkout v21.12

# 先编译主机版本（用于生成代码）
mkdir build-host && cd build-host
cmake ../cmake \
  -DCMAKE_BUILD_TYPE=Release \
  -Dprotobuf_BUILD_TESTS=OFF \
  -DCMAKE_INSTALL_PREFIX=../../install/protobuf-host
make -j$(nproc)
make install

# 编译Android版本
cd ..
mkdir build-android && cd build-android
cmake ../cmake \
  -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-34 \
  -DCMAKE_BUILD_TYPE=Release \
  -Dprotobuf_BUILD_TESTS=OFF \
  -Dprotobuf_BUILD_PROTOC_BINARIES=OFF \
  -DCMAKE_INSTALL_PREFIX=../../install/protobuf
make -j$(nproc)
make install
```

#### 3.2.5 编译Ceres Solver

```bash
cd third_party/build
git clone https://github.com/ceres-solver/ceres-solver.git
cd ceres-solver
git checkout 2.2.0

mkdir build-android && cd build-android
cmake .. \
  -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-34 \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_TESTING=OFF \
  -DBUILD_EXAMPLES=OFF \
  -DEIGEN_INCLUDE_DIR=../../install/eigen/include/eigen3 \
  -DCMAKE_INSTALL_PREFIX=../../install/ceres
make -j$(nproc)
make install
```

#### 3.2.6 编译Boost (iostreams)

```bash
cd third_party/build
wget https://boostorg.jfrog.io/artifactory/main/release/1.82.0/source/boost_1_82_0.tar.gz
tar -xzf boost_1_82_0.tar.gz
cd boost_1_82_0

# 配置Android工具链
cat > user-config.jam << EOF
using clang : android
:
$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android34-clang++
:
<archiver>$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ar
<ranlib>$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-ranlib
;
EOF

# 编译
./bootstrap.sh
./b2 \
  toolset=clang-android \
  target-os=android \
  --with-iostreams \
  --prefix=../../install/boost \
  link=static \
  variant=release \
  install
```

### 3.3 编译Cartographer

现在所有依赖都准备好了，编译Cartographer。

#### 3.3.1 修改Cartographer源码

```bash
cd cartographer

# 创建Android适配补丁
cat > android_patch.diff << 'EOF'
diff --git a/CMakeLists.txt b/CMakeLists.txt
index 1234567..abcdefg 100644
--- a/CMakeLists.txt
+++ b/CMakeLists.txt
@@ -20,6 +20,12 @@ set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH}
                       ${CMAKE_CURRENT_SOURCE_DIR}/cmake/modules)

+# Android特定配置
+if(ANDROID)
+  set(BUILD_GRPC OFF CACHE BOOL "Disable gRPC on Android")
+  add_definitions(-DGOOGLE_PROTOBUF_NO_RTTI)
+endif()
+
 include("${PROJECT_SOURCE_DIR}/cmake/functions.cmake")

 EOF

# 应用补丁 (如果有的话)
# patch -p1 < android_patch.diff
```

#### 3.3.2 创建Android构建配置

创建 `cartographer/CMakeLists.android.txt`:

```cmake
cmake_minimum_required(VERSION 3.25)
project(cartographer)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Android特定选项
if(ANDROID)
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -frtti -fexceptions")
    set(CMAKE_SHARED_LINKER_FLAGS "${CMAKE_SHARED_LINKER_FLAGS} -llog -landroid")

    # 禁用不支持的功能
    option(BUILD_GRPC "Build gRPC support" OFF)
    option(BUILD_PROMETHEUS "Build Prometheus support" OFF)
endif()

# 查找依赖
set(EIGEN3_INCLUDE_DIR "${CMAKE_SOURCE_DIR}/../third_party/install/eigen/include/eigen3")
set(Ceres_DIR "${CMAKE_SOURCE_DIR}/../third_party/install/ceres/lib/cmake/Ceres")
set(Protobuf_DIR "${CMAKE_SOURCE_DIR}/../third_party/install/protobuf/lib/cmake/protobuf")
set(LUA_INCLUDE_DIR "${CMAKE_SOURCE_DIR}/../third_party/install/lua/include")
set(LUA_LIBRARIES "${CMAKE_SOURCE_DIR}/../third_party/install/lua/lib/liblua.a")
set(BOOST_ROOT "${CMAKE_SOURCE_DIR}/../third_party/install/boost")

find_package(Eigen3 REQUIRED)
find_package(Ceres REQUIRED)
find_package(Protobuf REQUIRED)

# 包含原始Cartographer源码
add_subdirectory(cartographer)
```

#### 3.3.3 编译Cartographer

```bash
cd cartographer
mkdir build-android && cd build-android

cmake .. \
  -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-34 \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_GRPC=OFF \
  -DCMAKE_PREFIX_PATH="../third_party/install/eigen;../third_party/install/ceres;../third_party/install/protobuf;../third_party/install/boost" \
  -DCMAKE_INSTALL_PREFIX=../../cartographer-android/libs/arm64-v8a

make -j$(nproc)
make install
```

## 🔌 步骤4: 创建JNI接口

详见 `cartographer-android/jni/cartographer_jni.cpp`

## 📱 步骤5: 集成到Android应用

详见 `app/build.gradle.kts` 和 `app/src/main/`

## ✅ 步骤6: 测试

```bash
cd app
./gradlew assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

## 🐛 常见问题

### Q1: NDK版本不匹配
**错误**: `Your project is configured to use an unsupported version of the Android NDK`

**解决**:
```bash
# 检查NDK版本
ls $ANDROID_HOME/ndk/

# 在 gradle.properties 中指定
android.ndkVersion=27.0.12077973
```

### Q2: 编译Protobuf失败
**错误**: `protoc: error while loading shared libraries`

**解决**: 先编译主机版本protoc，再编译Android版本

### Q3: 链接错误 - undefined reference
**错误**: `undefined reference to 'google::protobuf::...'`

**解决**: 检查库链接顺序，确保 `-lprotobuf` 在最后

## 📊 编译产物

成功编译后，你将得到：

```
cartographer-android/libs/
├── arm64-v8a/
│   ├── libcartographer.so       (~15MB)
│   └── libcartographer_jni.so   (~2MB)
└── armeabi-v7a/                 (可选32位)
```

## 🚀 下一步

- 查看 `app/` 目录了解如何使用
- 阅读 `docs/API_REFERENCE.md` 了解JNI接口
- 参考 `docs/TUNING_GUIDE.md` 优化性能

## 📞 获取帮助

如遇到问题，请：
1. 查看 [常见问题](FAQ.md)
2. 提交 [Issue](https://github.com/yourusername/Cartographer-Android/issues)
3. 加入讨论群

---

**编译时间估算**:
- 首次完整编译: 1-2小时
- 仅Cartographer: 15-30分钟
- 增量编译: 5-10分钟
