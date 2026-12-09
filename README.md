# FingerThrow

Ouvrir `project.godot` avec Godot 4, puis lancer la scène (F6), ou utiliser `Lancer le prototype.cmd`.

- Maintenir le clic gauche et traverser le palet avec la souris pour le projeter. Le tactile est également pris en charge.
- Le lancer part à la sortie du palet, ou au relâchement sur celui-ci. Pas besoin de commencer le clic sur le palet.
- La vitesse et la direction proviennent de la moyenne temporelle des déplacements récents pendant le passage. Un segment traversant le cercle est détecté même si aucun événement ne tombe à l'intérieur.
- Le palet rebondit sur les quatre bords et ralentit avec une friction constante jusqu'à l'arrêt.
- **Tab** ouvre les réglages : rayon, friction, restitution du rebond, fenêtre de moyenne, multiplicateur, seuil et vitesse maximale. Les changements sont immédiats et valables pour la session. Les valeurs initiales sont exportées dans `debug_menu.gd`.
- **R** replace le palet en bas de l'écran.

Vérification automatisée : `Godot --headless --path . --script res://test_gameplay.gd`.

## Obstacle et ennemis

- `obstacle.gd` d?finit la classe `Obstacle` : rectangle central de 180 ? 90 px, collisions et rebonds du palet, y compris sur les coins.
- `enemi.gd` d?finit la classe `Enemi` : carr? initial de 60 ? 60 px. Le palet le d?truit avec une gerbe de particules.
- Les ennemis apparaissent au bord sup?rieur, ? des positions horizontales al?atoires libres. Par d?faut : une vague de 3 toutes les 6 secondes, arriv?es espac?es de 0,35 seconde, vitesse de 65 px/s. Les ennemis d?truits sont remplac?s par les vagues suivantes.
- Ils cherchent un chemin vers la zone de tir, recalcul? r?guli?rement pour contourner l'obstacle et les autres ennemis. Une oscillation et une s?paration locale rendent le d?placement irr?gulier. Les collisions emp?chent les travers?es ; un passage enti?rement bouch? les fait attendre.
- Lorsqu'un carre ennemi touche le cercle de tir ou le bas de l'ecran, il explose et retire une vie. Le compteur commence ? 3 ; ? z?ro, les d?placements ennemis et les vagues s'arr?tent.
- Tab : intervalle entre vagues (plus court = plus fr?quent), vitesse, nombre d'ennemis par vague et dimensions X/Y des objets. Le panneau d?file pour acc?der ? tous les r?glages. ? Recommencer (3 vies) ? r?initialise la partie.
- Cliquer et maintenir sur un rectangle pour le d?placer ? la souris ou au doigt. L'IA d'un ennemi est suspendue pendant son d?placement manuel.

## Zone de tir circulaire

La zone de tir est un cercle autour du point de spawn, de rayon initial 80 px. Tab permet de modifier son rayon et la hauteur du spawn mesuree depuis le bas (%). Ces reglages sont persistants ; l'ancien reglage de hauteur de bande est converti pour conserver la position du spawn. Le cercle reste entierement dans l'ecran.

Un tir est autorise uniquement si le centre du palet est dans le cercle. La viscosite s'arme apres la sortie du cercle, puis freine progressivement le palet a sa rentree, quelle que soit sa direction. Une entree rapide s'arrete vers le milieu de la corde traversee ; une entree lente s'arrete plus tot. Aucun recentrage apres ce freinage. Un arret naturel ailleurs ou une explosion replace le palet au spawn ; R le replace egalement.

Les ennemis descendent jusqu'au bas de l'ecran. Le contact de leur rectangle avec le cercle, ou avec le bord inferieur, retire une seule vie et les fait exploser.

## Pause et vie du palet

Le bouton rond « ⋯ » en haut à droite ouvre ou ferme le debug au toucher et à la souris. Tab reste disponible au clavier. Le panneau met la simulation en pause jusqu’à sa fermeture.

Deux réglages indépendants, réinitialisés à chaque lancer : « Rebonds max » compte les rebonds effectifs sur les bords et obstacles ; « Touches max » compte les ennemis détruits. Une valeur de 0 signifie illimité pour ce compteur. Atteindre l'une des limites positives fait exploser le palet en particules bleues et le replace au centre de la zone de tir, sans retirer une vie au joueur. Les deux compteurs sont affichés sous les vies. Valeurs initiales : 0 / 0.


Tous les reglages du debug sont sauvegardes a chaque modification dans `user://debug_settings.cfg` (dossier de donnees utilisateur Godot), puis restaures au lancement, y compris les dimensions des objets. Les vies, vagues et positions de la partie repartent de leur etat initial. Verification : `Godot --headless --path . --script res://test_settings.gd`.

Tab : « Nombre obstacles (max 10) » permet de choisir de 0 a 10 obstacles. Chaque ajout recoit une position aleatoire dans l'ecran, sans restriction de chevauchement. Les dimensions X/Y sont communes et chaque obstacle reste deplacable. Le palet et la navigation des ennemis prennent tous les obstacles en compte. Le nombre est sauvegarde avec les autres reglages ; les positions ajoutees sont regenerees au lancement.

## Retour de degats

Chaque perte de vie declenche une secousse de camera (amplitude initiale 8 px, decroissance rapide) et un voile rouge en vignette sur l'ecran. Les deux effets s'effacent en 0,3 seconde, y compris au game over, et sont reinitialises en recommencant. Le HUD reste fixe pendant la secousse.

## Extra life

Un ennemi vert marque d'un + donne une vie supplementaire quand le palet le touche, sans plafond a 3. Il utilise la meme navigation et compte comme une touche pour le budget du palet. Par defaut, un bonus s'ajoute toutes les 5 vagues, dans un emplacement aleatoire de la file d'arrivees et a une position horizontale aleatoire, avec une vitesse x2. Tab : « Bonus : toutes X vagues » et « Bonus : vitesse x », sauvegardes automatiquement. Un bonus qui touche la zone de tir ou le bas disparait sans faire perdre de vie.

## Mode sans ennemis et bonus statique

« Ennemis par vague » accepte 0 : cela supprime les ennemis presents, arrete les vagues et les extra lives verts, et masque les vies du joueur. Remettre une valeur positive relance les vagues avec 3 vies. Ce reglage est persistant.

Un bonus dore immobile est place dans la partie haute. Il se deplace au doigt ou par clic-glisse, explose simplement au contact du palet, sans donner de vie ni consommer le compteur de touches ennemies. Les ennemis le contournent comme un obstacle tant qu'il est visible. Il reapparait immediatement lorsque le palet respawn (explosion, arret naturel ou R), ou des que le palet rentre dans la zone de tir, sans attendre la fin du freinage. Seul un bonus detruit reapparait a ces occasions ; un bonus encore present conserve sa position. Chaque reapparition utilise une nouvelle position aleatoire dans l'aire de jeu, sans chevaucher les obstacles, les ennemis ou le palet. Si aucun emplacement ne convient, le bonus reste cache jusqu'au prochain respawn.

## Defenseurs

`defenseur.gd` ajoute un ennemi violet dont le bouclier bleu protege la face inferieure, orientee vers le joueur. Un impact frontal repousse le defenseur de 12 px au maximum (selon l'espace libre), reflechit le palet et compte comme un rebond ; il ne consomme pas le budget de touches ennemies. Les impacts lateraux et arriere le detruisent normalement et consomment une touche ennemie. La limite de rebonds a 0 reste illimitee.

Les defenseurs descendent sans mouvement erratique. Ils anticipent les obstacles et bonus sur au moins 110 px (davantage a grande vitesse), calculent un detour et commencent a se decaler avant le contact. Le chemin est recalcule regulierement ; leur corps et leur bouclier gardent une marge avec les obstacles. Ils reprennent leur descente des que le couloir est libre. Les reactions en chaine et le recul restent actifs. Ils retirent une vie en touchant le cercle de tir ou le bas, comme les ennemis ordinaires. Tab : « Defenseurs par vague », 1 par defaut, de 0 a 8, sauvegarde automatiquement. Ils s'ajoutent aux ennemis ordinaires ; « Ennemis par vague = 0 » les desactive aussi.

Verification specifique : `Godot --headless --path . --script res://test_defenders.gd`.

La « Vitesse de base (px/s) » est celle de l'ennemi classique et sert de reference commune : defenseur = vitesse de base × « Defenseurs : vitesse x » (1 par defaut), extra life vert = vitesse de base × « Bonus : vitesse x » (2 par defaut). Les multiplicateurs sont reglables entre 0,1 et 5 et sauvegardes. Modifier la vitesse de base ajuste immediatement tous les ennemis actifs.

Tab : le toggle persistant « Chain reaction » (desactive par defaut) fait exploser un defenseur et l'autre ennemi lorsqu'ils entrent en contact pendant sa descente ou son recul. Cela inclut les autres defenseurs et les extra lives verts, mais pas le bonus statique. Ces explosions ne retirent pas de vie au joueur, n'accordent pas d'extra life et ne consomment pas de touche ennemie du palet. L'impact sur le bouclier conserve son cout normal en rebond.

## Combos et palet rouge

Un compteur centre dans le tiers superieur apparait a partir de 2 ennemis detruits pendant le meme lancer (« 2 hits combo ! », etc.). Les ennemis verts comptent, ainsi que les deux victimes d'une chain reaction provoquee par le recul du palet. Les explosions autonomes entre ennemis et le bonus statique ne comptent pas.

A partir de 3 hits, le palet devient rouge et detruit les defenseurs de face en traversant leur bouclier, sans rebond. Le budget de touches ennemies s'applique toujours. Le pouvoir reste disponible pour le lancer suivant ; il faut de nouveau au moins 3 hits pendant ce lancer pour le renouveler. Avec moins de 3, le pouvoir expire en fin de lancer. Le lancer se termine a la rentree dans le cercle, a l'arret naturel, au respawn ou avant un nouveau swipe. Recommencer efface les combos et le pouvoir.

Verification : `Godot --headless --path . --script res://test_combos.gd`.

## Lanciers

`lancier.gd` ajoute des ennemis avec une pique vers le bas. Un contact frontal fait exploser le palet immediatement, sans rebond ni recul du lancier ; le palet rouge traverse la pique et detruit le lancier, comme un defenseur. Les impacts par le cote ou l'arriere detruisent le lancier et comptent pour les combos et les touches ennemies. Ils anticipent et contournent les obstacles en tenant compte de leur pique.

Tab : « Lanciers par vague » (0 a 8, 1 par defaut) et « Lanciers : vitesse x » (0,1 a 5, 1 par defaut). Les deux reglages sont sauvegardes. La vitesse est relative a la vitesse de base commune. Les vagues peuvent contenir seulement des lanciers ; pour desactiver toutes les vagues et les vies, mettre les trois nombres (ennemis classiques, defenseurs, lanciers) a 0. Un defenseur peut detruire un lancier par chain reaction, mais les lanciers ne la declenchent pas eux-memes.

Verification : `Godot --headless --path . --script res://test_lancers.gd`.

## Validation des tirs et navigation

Un swipe demarre un mouvement provisoire. Le lancer ne consomme le pouvoir combo que lorsque le centre du palet sort effectivement du cercle de tir. S'il s'arrete ou respawn sans en sortir, le pouvoir et le compteur precedents sont restaures. Les mouvements de souris restent suivis hors du cercle ; seule la position du centre du palet conditionne l'autorisation de lancer.

La navigation reutilise une grille par ennemi, remplit ses cellules occupees par rectangles (obstacles et voisins) et respecte les delais de recalcul meme lors d'un blocage. Les collisions de chain reaction sont verifiees par lot plutot qu'apres chaque ennemi. Les deplacements manuels et les obstacles mobiles sont pris en compte aux recalculs suivants.

Benchmark reproductible : `Godot --headless --path . --script res://benchmark_navigation.gd`. Test deterministe de 20 ennemis mixtes, 180 pas : CPU navigation avant refacto moyenne 10,35 ms, p95 20,38 ms, pic 66,93 ms ; apres moyenne 0,42 ms, p95 0,62 ms, pic 1,84 ms. Mesure locale sans rendu, pas une mesure du framerate complet ni une validation Android.


## Web PWA sur GitHub Pages et Android

Le preset **Web PWA** utilise le rendu Compatibility, un export Web sans threads et le mode standalone en portrait. Le workflow manuel **Publish Godot Web to GitHub Pages** installe le moteur et les templates officiels **4.7.2-stable**, g?n?re `index.html`, pr?pare le cache et publie le r?sultat comme artefact GitHub Pages. L'option `debug` du workflow choisit le template de d?bogage ? la place du template de publication.

### Premi?re publication

1. Placez les sources dans le d?p?t GitHub cible. Si `FingerThrow` n'a pas encore de d?p?t Git, initialisez-le ou copiez le projet dans un clone du d?p?t choisi. Les fichiers ? committer incluent `.github/workflows/deploy-web.yml`, `export_presets.cfg` et `web/`. Les sorties `build/` et `.godot/` sont ignor?es.
2. Dans **Settings ? Pages**, choisissez **GitHub Actions** comme source. Gardez la visibilit? voulue pour le d?p?t et v?rifiez les conditions d'acc?s du site Pages s?par?ment. Pages peut demander un abonnement compatible pour un d?p?t priv?, et un d?p?t priv? n'implique pas que le site soit priv?. [Configuration GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages)
3. Apr?s avoir pouss? les sources sur la branche par d?faut, ouvrez **Actions ? Publish Godot Web to GitHub Pages ? Run workflow**. Ouvrez l'URL HTTPS du d?ploiement. L'entr?e et les assets utilisent des chemins relatifs, compatibles avec `https://<compte>.github.io/<d?p?t>/`.
4. Pour publier une nouvelle version, poussez les sources et relancez le m?me workflow. Les commits seuls ne publient rien. Pour un autre prototype, reprenez le workflow, le preset et le dossier `web/`, puis adaptez les ic?nes et la version de Godot. Le nom de la PWA vient de `application/config/name`.

### Installation, cache et mises ? jour

- Dans Chrome Android, ouvrez l'URL HTTPS, attendez que le jeu d?marre, puis choisissez **Installer l'application** ou **Ajouter ? l'?cran d'accueil** dans le menu Chrome. Lancez une fois l'application install?e en ligne. Apr?s la mise en cache compl?te, fermez-la, passez en mode avion et relancez-la depuis son ic?ne. Le PC n'est pas n?cessaire pour jouer ? la version publi?e.
- Le Service Worker produit par Godot est adapt? lors de la pr?paration du bundle pour mettre en cache le `.wasm`, le `.pck`, le manifeste, les ic?nes et les autres fichiers d?s son installation. Le cache est propre ? l'URL du projet. Dans DevTools, v?rifiez **Application ? Service Workers** pour l'?tat *activated*, et **Cache Storage** pour `index.wasm` et `index.pck`.
- Pour r?cup?rer une version, rouvrez l'application en ligne. Si l'ancienne version tourne encore et qu'une mise ? jour est pr?te, le bouton **Installer la mise ? jour** recharge le jeu. Si la mise ? jour ne s'affiche pas, fermez les fen?tres de l'application et rouvrez-la en ligne.
- Godot conserve les fichiers `user://`, dont les r?glages du debug, dans IndexedDB. Une mise ? jour remplace le cache des fichiers du jeu et garde cette base. Utilisez la m?me URL, le m?me profil Chrome et un onglet normal. Effacer les donn?es du site ou changer de domaine ou de chemin peut faire perdre l'acc?s ? la sauvegarde. Android ou Chrome peuvent ?vincer le cache en cas de manque d'espace. [Export Web et stockage Godot](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)
- Au premier lancement de cette version Web sur Android, `mobile_debug_settings.cfg` applique une copie des réglages du laptop. Les réglages modifiés ensuite sur le téléphone sont conservés aux relances suivantes.

### D?bogage Android et v?rification locale

- Pour inspecter le t?l?phone, activez les **options d?veloppeur** et le **d?bogage USB** sur Android. Connectez le t?l?phone, acceptez l'autorisation et, depuis Chrome sur le PC, ouvrez `chrome://inspect/#devices`, puis **Inspect**. Vous pouvez v?rifier la console, le r?seau, le Service Worker et IndexedDB. Le clavier du PC dans la vue en miroir, ou un clavier physique Android, donne acc?s ? **Tab** pour le debug et **Entr?e** pour rejouer. [Chrome DevTools pour Android](https://developer.chrome.com/docs/devtools/remote-debugging)
- Avec Godot **4.7.2** et les templates de la m?me version install?s, exportez **Web PWA** vers `build/web/index.html`. Pr?parez le r?sultat avec `python web/prepare_pwa.py build/web`, puis servez-le avec `python -m http.server 8000 --bind 127.0.0.1 --directory build`. Ouvrez `http://localhost:8000/web/`. Pour simuler le mode avion, activez **Offline** dans DevTools apr?s activation du Service Worker, puis rechargez. Retirez le mode Offline pour tester une mise ? jour.
