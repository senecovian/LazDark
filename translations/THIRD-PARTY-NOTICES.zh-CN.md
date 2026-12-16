[English](../THIRD-PARTY-NOTICES.md) | **简体中文**

# 第三方声明

LazDark 使用 Free Pascal 运行时、Lazarus LCL 和 Windows 系统库。演示程序还使用 Lazarus 的 DateTimeCtrls 软件包。上述项目各自的许可证均适用。本仓库不分发这些项目的任何二进制文件。

以下项目为 LazDark 的实现提供了参考。LazDark 不包含从这两个项目复制或翻译而来的实现文件，也不依赖它们运行。

- [MetaDarkStyle，修订版本 7ffcc12](https://github.com/zamtmn/metadarkstyle/tree/7ffcc121eff86e30db092869337364295c865ccf) 为 Win32 控件集的集成及控件处理提供了参考。其中的 Double Commander 单元 `uwin32widgetsetdark.pas` 的版权归 Alexander Koblov 所有（© 2021–2024），采用 LGPL 2.1 或更高版本，并附有链接例外条款。采用 MIT 许可证的 `udarkstyle.pas` 的版权归 Richard Yu（© 2019–2021）和 Alexander Koblov（© 2019–2022）所有。LazDark 采用 MetaDarkStyle 所使用的链接例外条款。
- [win32-darkmodelib，修订版本 e8ec95b](https://github.com/ozone10/win32-darkmodelib/tree/e8ec95ba631462f01e238e63f7d06c1e6829a7a1) 为 Windows 内部版本检查、原生主题选择及渲染回退方式提供了参考。该项目的版权归 ozone10 所有（© 2025–2026），采用 MPL 2.0 许可证，部分代码采用 MIT 许可证，其中包括来自 [win32-darkmode](https://github.com/ysc3839/win32-darkmode) 的工作成果。

[LICENSE](../LICENSE) 中的 [GNU 宽通用公共许可证 2.1（LGPL 2.1）](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html) 原文取自 Free Pascal 3.2.2 发行版中的 `rtl/COPYING.txt`。
