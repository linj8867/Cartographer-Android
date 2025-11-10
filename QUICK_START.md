# Cartographer Android - 快速开始指南

## 🚀 5分钟快速开始

### 步骤1: 克隆项目 (30秒)

```bash
git clone https://github.com/yourusername/Cartographer-Android.git
cd Cartographer-Android
```

### 步骤2: 一键编译 (1-2小时，自动化)

```bash
# 赋予执行权限
chmod +x scripts/*.sh

# 一键编译全部
./scripts/build_all.sh
```

编译过程中会自动完成：
- ✅ 检查环境
- ✅ 下载Cartographer源码
- ✅ 编译6个依赖库
- ✅ 编译Cartographer
- ✅ 生成Android .so库

**喝杯咖啡，等待编译完成！☕**

### 步骤3: 打开Android项目 (1分钟)

```bash
# 使用Android Studio打开项目
# File -> Open -> 选择 Cartographer-Android/app
```

或命令行：
```bash
cd app
./gradlew assembleDebug
```

### 步骤4: 运行示例应用 (1分钟)

```bash
# 连接Android设备
adb devices

# 安装APK
adb install app/build/outputs/apk/debug/app-debug.apk

# 启动应用
adb shell am start -n com.cartographer.demo/.MainActivity
```

## ✅ 验证安装

### 检查编译产物

```bash
# 检查依赖库
ls -lh third_party/install/*/lib/

# 应输出:
# eigen/       (头文件)
# lua/lib/liblua.a
# protobuf/lib/libprotobuf.a
# glog/lib/libglog.a
# ceres/lib/libceres.a
# boost/lib/libboost_iostreams.a

# 检查Cartographer库
ls -lh cartographer-android/libs/arm64-v8a/

# 应输出:
# libcartographer.so (~15MB)
# libcartographer-jni.so (~2MB)
```

### 运行测试

```bash
cd app
./gradlew test
```

## 📱 最小示例代码

创建一个新的Activity使用Cartographer：

```kotlin
import com.cartographer.slam.CartographerNative

class MyActivity : AppCompatActivity() {
    private lateinit var cartographer: CartographerNative
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        // 1. 初始化
        cartographer = CartographerNative()
        val success = cartographer.initialize(
            configDirectory = "${getExternalFilesDir(null)}/cartographer",
            configBasename = "android_2d.lua"
        )
        
        if (success) {
            // 2. 开始SLAM
            val trajectoryId = cartographer.startTrajectory()
            
            // 3. 添加传感器数据
            cartographer.addRangefinderData(
                timestampNs = System.nanoTime(),
                ranges = floatArrayOf(1.0f, 2.0f, 3.0f),
                angles = floatArrayOf(0.0f, 0.01f, 0.02f)
            )
            
            // 4. 获取位姿
            val pose = cartographer.getCurrentPose()
            Log.d("SLAM", "位置: (${pose?.x}, ${pose?.y})")
        }
    }
    
    override fun onDestroy() {
        super.onDestroy()
        cartographer.finishTrajectory()
        cartographer.destroy()
    }
}
```

## 🎯 常用命令

### 编译相关

```bash
# 仅编译依赖库
./scripts/build_dependencies.sh

# 仅编译Cartographer
./scripts/build_cartographer.sh

# 清理编译产物
rm -rf third_party/build/*
rm -rf cartographer/build-android
```

### 调试相关

```bash
# 查看JNI日志
adb logcat | grep CartographerJNI

# 查看崩溃堆栈
adb logcat | ndk-stack -sym app/build/intermediates/cmake/debug/obj/arm64-v8a

# 性能分析
adb shell simpleperf record -p <pid>
```

### 设备相关

```bash
# 查看设备ABI
adb shell getprop ro.product.cpu.abi

# 查看应用.so库
adb shell run-as com.cartographer.demo ls -l lib/arm64-v8a/

# 推送配置文件
adb push app/src/main/assets/config/android_2d.lua /sdcard/Android/data/com.cartographer.demo/files/cartographer/
```

## 🐛 遇到问题？

### 问题1: 编译失败

**检查环境**:
```bash
./scripts/setup_environment.sh
```

**查看详细日志**:
```bash
./scripts/build_all.sh 2>&1 | tee build.log
```

### 问题2: 应用崩溃

**检查依赖**:
```bash
adb shell
cd /data/app/com.cartographer.demo-*/lib/arm64-v8a
ls -l
```

应包含：
- libcartographer-jni.so
- libc++_shared.so

### 问题3: 配置文件错误

**确认文件存在**:
```bash
adb shell ls /sdcard/Android/data/com.cartographer.demo/files/cartographer/
```

应包含：
- android_2d.lua
- map_builder.lua
- trajectory_builder.lua

## 📚 下一步学习

1. **阅读详细文档**: [BUILD_GUIDE.md](docs/BUILD_GUIDE.md)
2. **了解API**: 查看 [CartographerNative.kt](app/src/main/java/com/cartographer/demo/CartographerNative.kt)
3. **调优性能**: [PROJECT_SUMMARY.md](PROJECT_SUMMARY.md) - 性能优化章节
4. **加入社区**: GitHub Issues / Discussions

## 💡 提示

- **首次编译**: 需要1-2小时，之后增量编译仅需5-10分钟
- **网络问题**: 依赖下载可能较慢，建议使用代理或镜像
- **磁盘空间**: 确保至少20GB可用空间
- **设备要求**: Android 8.0+ (API 26), 4GB+ RAM

---

**快速链接**:
- [完整文档](README.md)
- [编译指南](docs/BUILD_GUIDE.md)
- [项目总结](PROJECT_SUMMARY.md)

**问题反馈**: [GitHub Issues](https://github.com/yourusername/Cartographer-Android/issues)

祝你使用愉快！🎉
