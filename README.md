<p align="center">
  <img src="docs/images/logo.png" alt="LumenRT" width="200">
</p>

# LumenRT

**[下载最新版](https://github.com/CeroxeAnivie/LumenRT/releases)**　·　[安装说明](docs/setup.md)　·　[兼容性与版本搭配](docs/compatibility.md)　·　[常见问题](docs/troubleshooting.md)

LumenRT 是一款适用于 Minecraft Java 版的 Iris 光影包。它保留原版的像素纹理和方形日月，用局部光线追踪表现灯火投影、墙面反光与水中倒影。支持 OpenGL 和 Vulkan，无需硬件光追。

[![蓝调暮色中的水上鸟居，浮灯在水面投下金色倒影](docs/images/jetty.jpg)](docs/images/jetty.jpg)

<p align="center">
  <a href="docs/images/forest.jpg"><img src="docs/images/forest.jpg" width="49%" alt="夕阳照进林谷，金色光束穿过白桦树冠"></a>
  <a href="docs/images/lanterns.jpg"><img src="docs/images/lanterns.jpg" width="49%" alt="窗边的书桌与灯光下的彩色书脊"></a>
</p>

*游戏内实拍 · 极致画质 · LabPBR 材质。林谷使用琥珀配色，鸟居与书房使用冷银。点击图片查看大图。*

## 安装

1. 安装和游戏版本匹配的 Fabric API、Iris 和 Sodium。更换图形后端后重启游戏。
2. 在[发布页](https://github.com/CeroxeAnivie/LumenRT/releases)下载最新发布的 `LumenRT-*.zip` 附件，直接放入 Iris 的光影包文件夹，无需解压。
3. 在光影包列表中选中 LumenRT，点击「应用」。

默认使用「性能优先」和「冷银」。配色从暖到冷依次为「琥珀」「原野」「冷银」。切换性能档位不会重置调色和曝光。白平衡、测光、色调曲线和昼夜曝光见[画面设置](docs/tuning.md)。

## 使用指南

- [画质预设、调色与曝光](docs/tuning.md)
- [材质包与近景视差](docs/materials.md)
- [光照、水面与天气](docs/features.md)
- [加载失败、黑面与拖影](docs/troubleshooting.md)

© 2026 CeroxeAnivie · [使用条款](LICENSE)
