#!/bin/bash
#
# Cartographer Android - 一键完整构建脚本
# 功能: 自动执行所有构建步骤
#

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# 颜色输出
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}"
cat << "EOF"
╔══════════════════════════════════════════════════════════╗
║                                                          ║
║     ██████╗ █████╗ ██████╗ ████████╗ ██████╗            ║
║    ██╔════╝██╔══██╗██╔══██╗╚══██╔══╝██╔═══██╗           ║
║    ██║     ███████║██████╔╝   ██║   ██║   ██║           ║
║    ██║     ██╔══██║██╔══██╗   ██║   ██║   ██║           ║
║    ╚██████╗██║  ██║██║  ██║   ██║   ╚██████╔╝           ║
║     ╚═════╝╚═╝  ╚═╝╚═╝  ╚═╝   ╚═╝    ╚═════╝            ║
║                                                          ║
║           Cartographer Android Builder                  ║
║                                                          ║
╚══════════════════════════════════════════════════════════╝
EOF
echo -e "${NC}"

echo ""
echo -e "${GREEN}开始完整构建流程...${NC}"
echo ""

START_TIME=$(date +%s)

# 步骤1: 环境设置
echo -e "${GREEN}[步骤 1/4] 环境设置${NC}"
bash "$SCRIPT_DIR/setup_environment.sh"
echo ""

# 加载环境变量
source "$SCRIPT_DIR/../.env"

# 步骤2: 编译依赖库
echo -e "${GREEN}[步骤 2/4] 编译依赖库${NC}"
echo "这可能需要 30-60 分钟，请耐心等待..."
bash "$SCRIPT_DIR/build_dependencies.sh"
echo ""

# 步骤3: 编译Cartographer
echo -e "${GREEN}[步骤 3/4] 编译 Cartographer${NC}"
echo "这可能需要 15-30 分钟..."
bash "$SCRIPT_DIR/build_cartographer.sh"
echo ""

# 步骤4: 创建JNI包装
echo -e "${GREEN}[步骤 4/4] 创建 JNI 包装${NC}"
# JNI包装将在下一步创建
echo "JNI包装文件位于: $CARTOGRAPHER_ANDROID_ROOT/cartographer-android/jni/"
echo ""

END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))
MINUTES=$((ELAPSED / 60))
SECONDS=$((ELAPSED % 60))

echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║                                                          ║${NC}"
echo -e "${GREEN}║                  构建完成! 🎉                            ║${NC}"
echo -e "${GREEN}║                                                          ║${NC}"
echo -e "${GREEN}║  总耗时: ${MINUTES} 分 ${SECONDS} 秒                                      ║${NC}"
echo -e "${GREEN}║                                                          ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo "下一步:"
echo "  1. 查看 cartographer-android/jni/ 目录了解JNI接口"
echo "  2. 将库集成到 Android 项目"
echo "  3. 参考 app/ 目录的示例应用"
echo ""
echo "详细文档: docs/BUILD_GUIDE.md"
echo ""
