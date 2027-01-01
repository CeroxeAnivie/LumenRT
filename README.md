# LumenRT 1.0.0 RC6

LumenRT 是面向 Minecraft Java 1.20.x、1.21.x 和 26.x 的 Iris 光影包。它保留了原版的像素风格和方形日月，用局部光线追踪处理灯光、阴影和间接照明，支持水面反射、折射及 LabPBR 1.3 材质。

支持 OpenGL；26.3 至 26.4.1 搭配表中 Iris 1.12 系列还可使用 Vulkan。无需硬件光追支持。

[版本搭配](docs/compatibility.md) · [安装说明](docs/setup.md) · [画面设置](docs/tuning.md) · [常见问题](docs/troubleshooting.md)

![暮色中的水上鸟居，夕阳与灯火映在浅滩上](docs/images/jetty.jpg)

| [![落日下的浅滩与远山](docs/images/river.jpg)](docs/images/river.jpg) | [![藏书楼里，吊灯和灵魂灯笼照亮木制书架](docs/images/lanterns.jpg)](docs/images/lanterns.jpg) |
|:---:|:---:|
| 浅滩落日 | 藏书楼灯火 |

*实拍于 Minecraft Java 26.2，使用 RC6「极致画质」、琥珀配色和 LabPBR 资源包。也可直接使用原版材质。*

## 安装

1. 安装和游戏版本匹配的 Fabric API、Iris 和 Sodium。更换图形后端后重启游戏。
2. 将 `LumenRT-1.0.0-rc6.zip` 放入 Iris 的光影包文件夹。
3. 在光影包列表中选中 LumenRT，点击「应用」。

默认使用「性能优先」和「琥珀」。切换性能档位不会重置调色和曝光。白平衡、测光、色调曲线和昼夜曝光见[画面设置](docs/tuning.md)。

## 使用指南

- [画质预设、调色与曝光](docs/tuning.md)
- [材质包与近景视差](docs/materials.md)
- [光照、水面与天气](docs/features.md)
- [加载失败、黑面与拖影](docs/troubleshooting.md)

© 2026 CeroxeAnivie · [使用条款](LICENSE)
