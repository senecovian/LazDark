[English](../THIRD-PARTY-NOTICES.md) | **Русский**

# Уведомления о сторонних проектах

LazDark использует среду выполнения Free Pascal, Lazarus LCL и системные библиотеки Windows. Демонстрационное приложение также использует пакет Lazarus DateTimeCtrls. На них распространяются соответствующие лицензии. Этот репозиторий не распространяет двоичные файлы этих проектов.

При разработке учитывался опыт следующих проектов. LazDark не содержит скопированных или переведённых файлов реализации ни одного из них и не зависит от них во время выполнения.

- [MetaDarkStyle, ревизия 7ffcc12](https://github.com/zamtmn/metadarkstyle/tree/7ffcc121eff86e30db092869337364295c865ccf) послужил ориентиром при интеграции набора виджетов Win32 и обработке элементов управления. Его модуль Double Commander `uwin32widgetsetdark.pas`: copyright © 2021–2024 Alexander Koblov, LGPL 2.1 или более поздняя версия с исключением для компоновки. Модуль `udarkstyle.pas` под лицензией MIT: copyright © 2019–2021 Richard Yu и © 2019–2022 Alexander Koblov. LazDark использует исключение для компоновки из MetaDarkStyle.
- [win32-darkmodelib, ревизия e8ec95b](https://github.com/ozone10/win32-darkmodelib/tree/e8ec95ba631462f01e238e63f7d06c1e6829a7a1) послужил ориентиром при проверке сборок Windows, выборе нативных тем и резервных способов отрисовки. Copyright © 2025–2026 ozone10, MPL 2.0 с частями под лицензией MIT, включая наработки [win32-darkmode](https://github.com/ysc3839/win32-darkmode).

Текст [GNU Lesser General Public License 2.1](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html) в [LICENSE](../LICENSE) воспроизведён из дистрибутива Free Pascal 3.2.2, файл `rtl/COPYING.txt`.
