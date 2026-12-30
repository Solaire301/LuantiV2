# Akathisie Engine sur Luanti 5.18.1

Portage et réparations du 29 décembre 2026. Base : source officielle Luanti, tag 5.18.1.
Le détail est dans `changements/` :

- `1-portage.patch` : tes changements reportés sur la 5.18.1.
- `2-reparations.patch` : menu pause (Échap) en mode autonome, noms des réglages du shader.

Testé sous Linux : compilation, tests unitaires, démarrage autonome, Échap, tramage et aberration chromatique.
Non testé : tout ce qui concerne Windows (compilation, dossier %APPDATA%, `package_game`, Steamworks).

## Étape 5 : compiler avec GitHub Actions

1. Mets le contenu de ce dossier dans un dépôt GitHub (avec le dossier `.github`).
2. Onglet Actions : attends le workflow `windows`, tâche « VS 2026 x64 ».
3. Télécharge le fichier qui finit par `-msvc.zip` et décompresse-le.
4. Copie ton jeu dans `games\mon_jeu\`.
5. À la racine (à côté du dossier `bin`), crée `minetest.conf` :

       standalone_mode = true
       standalone_gameid = mon_jeu

6. Lance `bin\luanti.exe`.

Vérifie : le jeu démarre directement, Échap ouvre le menu, les effets se voient,
« Exit to OS » et « Exit to Menu » ferment le jeu.

## Paquet autonome (après le test ci-dessus)

À lancer sous Windows, avec les dépendances installées comme dans `.github/workflows/windows.yml`
(ajouter les options vcpkg indiquées dans ce fichier) :

    cmake -S . -B build -A x64 -DRUN_IN_PLACE=OFF -DBUILD_GAME_PACKAGE=ON -DGAME_PACKAGE_ID=mon_jeu -DGAME_PACKAGE_SOURCE_DIR=C:/chemin/mon_jeu -DGAME_PACKAGE_NAME="Mon Jeu"
    cmake --build build --config Release --target package_game
