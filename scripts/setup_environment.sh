#!/bin/bash
#
# Cartographer Android - 环境设置脚本
# 功能: 检查和设置所有必需的环境变量和工具
#

set -e  # 遇到错误立即退出

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

echo_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

echo_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查命令是否存在
check_command() {
    if ! command -v $1 &> /dev/null; then
        echo_error "$1 未安装"
        return 1
    else
        echo_info "$1 已安装: $(command -v $1)"
        return 0
    fi
}

echo_info "========================================"
echo_info "  Cartographer Android 环境检查"
echo_info "========================================"
echo ""

# 检查操作系统
echo_info "操作系统: $(uname -s)"
echo_info "架构: $(uname -m)"
echo ""

# 检查必需工具
echo_info "检查必需工具..."
MISSING_TOOLS=0

for tool in git cmake make wget python3; do
    if ! check_command $tool; then
        MISSING_TOOLS=$((MISSING_TOOLS + 1))
    fi
done

if [ $MISSING_TOOLS -ne 0 ]; then
    echo_error "缺少 $MISSING_TOOLS 个必需工具"
    echo_info "请运行以下命令安装:"
    echo "  Ubuntu: sudo apt-get install -y git cmake make wget python3 build-essential"
    echo "  macOS:  brew install git cmake make wget python3"
    exit 1
fi

echo ""

# 检查Android NDK
echo_info "检查 Android NDK..."

if [ -z "$ANDROID_NDK_HOME" ]; then
    echo_warn "ANDROID_NDK_HOME 环境变量未设置"

    # 尝试自动检测
    POSSIBLE_LOCATIONS=(
        "$HOME/Android/Sdk/ndk"
        "$HOME/Library/Android/sdk/ndk"
        "/opt/android-sdk/ndk"
    )

    for loc in "${POSSIBLE_LOCATIONS[@]}"; do
        if [ -d "$loc" ]; then
            # 查找最新版本
            LATEST_NDK=$(ls -1 "$loc" | sort -V | tail -n1)
            if [ -n "$LATEST_NDK" ]; then
                export ANDROID_NDK_HOME="$loc/$LATEST_NDK"
                echo_info "自动检测到 NDK: $ANDROID_NDK_HOME"
                break
            fi
        fi
    done

    if [ -z "$ANDROID_NDK_HOME" ]; then
        echo_error "无法找到 Android NDK"
        echo_info "请下载并安装 NDK r27:"
        echo "  1. 访问 https://developer.android.com/ndk/downloads"
        echo "  2. 或通过 Android Studio SDK Manager 安装"
        echo "  3. 设置环境变量:"
        echo "     export ANDROID_NDK_HOME=/path/to/ndk"
        exit 1
    fi
else
    echo_info "ANDROID_NDK_HOME: $ANDROID_NDK_HOME"
fi

# 验证NDK版本
NDK_VERSION_FILE="$ANDROID_NDK_HOME/source.properties"
if [ -f "$NDK_VERSION_FILE" ]; then
    NDK_VERSION=$(grep "Pkg.Revision" "$NDK_VERSION_FILE" | cut -d'=' -f2 | tr -d ' ')
    echo_info "NDK 版本: $NDK_VERSION"

    # 检查版本是否 >= 27
    MAJOR_VERSION=$(echo $NDK_VERSION | cut -d'.' -f1)
    if [ "$MAJOR_VERSION" -lt 27 ]; then
        echo_warn "NDK 版本过低 (当前: $NDK_VERSION, 推荐: 27+)"
        echo_warn "建议升级到 NDK r27 或更高版本"
    fi
else
    echo_warn "无法检测 NDK 版本"
fi

# 检查CMake版本
echo ""
echo_info "检查 CMake 版本..."
CMAKE_VERSION=$(cmake --version | head -n1 | cut -d' ' -f3)
echo_info "CMake 版本: $CMAKE_VERSION"

CMAKE_MAJOR=$(echo $CMAKE_VERSION | cut -d'.' -f1)
CMAKE_MINOR=$(echo $CMAKE_VERSION | cut -d'.' -f2)

if [ "$CMAKE_MAJOR" -lt 3 ] || ([ "$CMAKE_MAJOR" -eq 3 ] && [ "$CMAKE_MINOR" -lt 18 ]); then
    echo_warn "CMake 版本过低 (当前: $CMAKE_VERSION, 推荐: 3.25+)"
fi

# 设置项目环境变量
echo ""
echo_info "设置项目环境变量..."

export CARTOGRAPHER_ANDROID_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export THIRD_PARTY_DIR="$CARTOGRAPHER_ANDROID_ROOT/third_party"
export BUILD_DIR="$THIRD_PARTY_DIR/build"
export INSTALL_DIR="$THIRD_PARTY_DIR/install"
export ANDROID_ABI="${ANDROID_ABI:-arm64-v8a}"
export ANDROID_PLATFORM="${ANDROID_PLATFORM:-android-34}"
export NUM_JOBS="${NUM_JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"

echo_info "项目根目录: $CARTOGRAPHER_ANDROID_ROOT"
echo_info "构建目录: $BUILD_DIR"
echo_info "安装目录: $INSTALL_DIR"
echo_info "目标架构: $ANDROID_ABI"
echo_info "目标平台: $ANDROID_PLATFORM"
echo_info "并行任务数: $NUM_JOBS"

# 创建必要的目录
mkdir -p "$BUILD_DIR"
mkdir -p "$INSTALL_DIR"

# 保存环境变量到文件
ENV_FILE="$CARTOGRAPHER_ANDROID_ROOT/.env"
cat > "$ENV_FILE" << EOF
# Cartographer Android 环境变量
# 自动生成于: $(date)

export ANDROID_NDK_HOME="$ANDROID_NDK_HOME"
export CARTOGRAPHER_ANDROID_ROOT="$CARTOGRAPHER_ANDROID_ROOT"
export THIRD_PARTY_DIR="$THIRD_PARTY_DIR"
export BUILD_DIR="$BUILD_DIR"
export INSTALL_DIR="$INSTALL_DIR"
export ANDROID_ABI="$ANDROID_ABI"
export ANDROID_PLATFORM="$ANDROID_PLATFORM"
export NUM_JOBS="$NUM_JOBS"
EOF

echo ""
echo_info "环境变量已保存到: $ENV_FILE"
echo_info "下次使用时可以执行: source $ENV_FILE"

# 检查磁盘空间
echo ""
echo_info "检查磁盘空间..."
AVAILABLE_SPACE=$(df -h "$CARTOGRAPHER_ANDROID_ROOT" | awk 'NR==2 {print $4}')
echo_info "可用空间: $AVAILABLE_SPACE"

# 简单的空间检查（GB）
SPACE_GB=$(df -BG "$CARTOGRAPHER_ANDROID_ROOT" | awk 'NR==2 {print $4}' | sed 's/G//')
if [ "$SPACE_GB" -lt 20 ]; then
    echo_warn "可用磁盘空间不足 20GB，可能导致编译失败"
fi

echo ""
echo_info "========================================"
echo_info "  环境检查完成!"
echo_info "========================================"
echo ""
echo_info "下一步: 运行 ./scripts/build_all.sh 开始编译"
echo ""

# 导出环境变量供后续脚本使用
cat >> ~/.bashrc << EOF

# Cartographer Android Environment (added by setup script)
if [ -f "$ENV_FILE" ]; then
    source "$ENV_FILE"
fi
EOF

echo_info "环境变量已添加到 ~/.bashrc"
echo_info "运行 'source ~/.bashrc' 或重新打开终端生效"
