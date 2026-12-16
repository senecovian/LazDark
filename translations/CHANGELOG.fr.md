[English](../CHANGELOG.md) | **Français**

# Journal des modifications

## 0.2.0

### Ajouts
- Éditeur de fiches clair expérimental, avec basculement en cours d'exécution depuis le menu LazDark.
- Coches épaisses facultatives.
- Texte bleu-vert clair facultatif dans l'inspecteur d'objets.
- Points de grille plus clairs facultatifs dans le concepteur de fiches, activés par défaut.
- Options permettant de masquer le séparateur de menu, d'utiliser une barre de menus plus claire et de supprimer le fond de la barre d'état.
- Paramètre de compatibilité Windows 10, activé par défaut.
- Prise en charge des mises à jour via Online Package Manager (OPM).
- Script d'installation du jeu de couleurs de l'éditeur.
- Compatibilité des paquets avec les widgetsets autres que Win32, sans rendu en mode sombre.

### Améliorations
- Rendu natif des contrôles et menus contextuels de Windows 11.
- Rendu des cases à cocher et boutons radio de Windows 10 avec glyphes anticrénelés.
- Rendu des barres de défilement et réduction du scintillement.
- Glyphes de développement des arborescences natives et de VirtualTreeView.
- Boutons à deux parties, flèches déroulantes, séparateurs et fonds de sélection des barres d'outils.
- Rendu de la barre d'état, y compris les panneaux à dessin personnalisé et les poignées de redimensionnement.
- Disposition des paramètres IDE et organisation du menu LazDark.
- Accent de l'onglet sélectionné activé par défaut.
- Les boîtes modernes de sélection de fichiers et de dossiers conservent désormais le style Windows.

### Corrections
- Barres de défilement blanches pendant le défilement sous Windows 10.
- Initialisation des barres de défilement et scintillement avant le basculement du thème en cours d'exécution.
- Couleurs incorrectes à la jonction des barres de défilement.
- Mise à jour du thème des boîtes de dialogue ouvertes et des barres de défilement temporairement masquées.
- Fonds des titres de cadres de groupe.
- Couleurs de plumes système mises en cache après un changement de thème.
- Libellés `TBitBtn` mis en cache après un changement de thème.
- Fonds des menus contextuels pendant les animations d'ouverture.
- Rendu des boutons radio dans les boîtes de dialogue de tâches.
- Texte de la palette de composants et flèches du concepteur de menus.
- Couleurs du séparateur de marge de l'éditeur de code source.
- Démarrage de la démonstration et chargement du concepteur.

### Autres
- Extension des vérifications du composant et du module d'exécution.
- Mise à jour de la documentation, de la démonstration et des captures d'écran.

## 0.1.0

- Mode sombre pour les applications Lazarus Win32 et l'IDE, avec les modes System, Light et Dark.
- Composant `TLazDark` et API Pascal.
- Rendu natif et personnalisé par famille de contrôles.
- Accents facultatifs des onglets et champs de saisie, surbrillances arrondies des barres d'outils, biseaux plats et palette d'origine de LazDark.
- Jeu de couleurs LazDark distinct pour l'éditeur.
