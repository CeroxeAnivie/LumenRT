# LumenRT

LumenRT 是为 Minecraft Java 26.x 编写的 Iris 光影包。它保留了原版的像素风格和方形日月，用局部光线追踪处理灯光、阴影和间接照明，支持水面反射、折射及 LabPBR 1.3 材质。

使用 OpenGL，无需硬件光追支持。

[下载光影包](https://github.com/CeroxeAnivie/LumenRT/releases/download/v1.0.0-rc3/LumenRT-1.0.0-rc3.zip) · [版本搭配](docs/compatibility.md) · [安装说明](docs/setup.md) · [常见问题](docs/troubleshooting.md)

![黄昏的木栈桥，岸边的灯笼映在浅水里](docs/images/jetty.jpg)

| ![普通灯笼和灵魂灯笼照亮同一间屋子](docs/images/lanterns.jpg) | ![河面上倒映着两岸的山坡](docs/images/river.jpg) |
|:---:|:---:|
| 室内灯光 | 晴天的河谷 |

*截图来自 Java 26.2，使用「性能优先」预设和 LabPBR 资源包。LumenRT 也能直接搭配原版材质使用。*

## 安装

1. 安装和游戏版本匹配的 Fabric API、Iris 和 Sodium。**26.4 和 26.4.1 先把图形后端改成 OpenGL，再重启游戏。**
2. 下载 [LumenRT-1.0.0-rc3.zip](https://github.com/CeroxeAnivie/LumenRT/releases/download/v1.0.0-rc3/LumenRT-1.0.0-rc3.zip)，将压缩包放入 Iris 的光影包文件夹。
3. 在光影包列表中选中 LumenRT，点击「应用」。

默认预设为「性能优先」。RC3 在「色彩与风格」和「亮度与曝光」中加入了分区调色、黑白位和自动曝光范围。任一设置偏离预设后，预设栏显示「自定义」。

## 使用指南

- [画质预设、调色与曝光](docs/tuning.md)
- [材质包与近景视差](docs/materials.md)
- [光照、水面与天气](docs/features.md)
- [加载失败、黑面与拖影](docs/troubleshooting.md)

© 2026 CeroxeAnivie · [使用条款](LICENSE)
