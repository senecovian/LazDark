[English](../THIRD-PARTY-NOTICES.md) | **Français**

# Mentions relatives aux tiers

LazDark utilise le runtime Free Pascal, la LCL de Lazarus et les bibliothèques système Windows. La démonstration utilise aussi le paquet Lazarus DateTimeCtrls. Leurs licences respectives s'appliquent. Ce dépôt ne distribue aucun binaire issu de ces projets.

Les projets suivants ont servi de référence pour l'implémentation. LazDark ne contient aucun fichier d'implémentation copié ou traduit de ces deux projets et n'en dépend pas à l'exécution.

- [MetaDarkStyle, révision 7ffcc12](https://github.com/zamtmn/metadarkstyle/tree/7ffcc121eff86e30db092869337364295c865ccf) a servi de référence pour l'intégration du widgetset Win32 et la gestion des contrôles. Son unité Double Commander `uwin32widgetsetdark.pas` est sous copyright © 2021–2024 Alexander Koblov, LGPL 2.1 ou ultérieure avec exception de liaison. Le fichier `udarkstyle.pas`, sous licence MIT, est sous copyright © 2019–2021 Richard Yu et © 2019–2022 Alexander Koblov. LazDark adopte l'exception de liaison utilisée par MetaDarkStyle.
- [win32-darkmodelib, révision e8ec95b](https://github.com/ozone10/win32-darkmodelib/tree/e8ec95ba631462f01e238e63f7d06c1e6829a7a1) a servi de référence pour la vérification des builds Windows, la sélection des thèmes natifs et les solutions de repli du rendu. Le projet est sous copyright © 2025–2026 ozone10, MPL 2.0 avec des parties sous licence MIT, dont des travaux issus de [win32-darkmode](https://github.com/ysc3839/win32-darkmode).

La [Licence publique générale limitée GNU 2.1](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html) figurant dans [LICENSE](../LICENSE) est reproduite depuis la distribution Free Pascal 3.2.2, fichier `rtl/COPYING.txt`.
