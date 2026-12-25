# mKOBO : guide de l'utilisateur

Version 1.4.0, macOS 14 ou plus, Mac Apple Silicon.

mKOBO cherche des livres, des BD et des livres audio gratuits et légaux, puis les envoie sur votre liseuse, votre tablette ou un dossier Google Drive. Il n'héberge aucun livre. Le domaine public varie selon les pays : vérifiez le statut d'un titre chez vous.

![La fenêtre principale](img/main-fr.jpg)

## Chercher

Tapez un titre, un auteur ou une série. Les onglets filtrent les livres, les BD et l'audio. Le menu à côté de la vue et le panneau latéral filtrent la langue (français, anglais, espagnol, italien).

| Bibliothèque | Contenu |
| --- | --- |
| Project Gutenberg | Livres EPUB du domaine public |
| Wikisource | Textes exportés en EPUB, sur recherche seulement |
| Internet Archive | EPUB en accès libre, hors prêt ; BD d'avant 1931, sur recherche seulement |
| LibriVox | Livres audio lus par des bénévoles |
| BEQ · Québec | EPUB en français |
| Pepper&Carrot | BD de David Revoy (CC-BY 4.0), assemblée en CBZ à l'envoi |

Un même titre trouvé à plusieurs endroits n'apparaît qu'une fois. « Afficher plus de résultats », en bas de la galerie, charge la suite. La galerie existe en vignettes et en liste.

## Choisir

En vignettes, un clic sur la couverture coche le titre et un clic sous la couverture ouvre sa fiche. En liste, un clic sur la ligne coche le titre et le bouton i ouvre la fiche. La fiche donne le résumé, le fichier à envoyer, les autres éditions et la page source. Sous macOS 15 ou plus, un résumé écrit dans une autre langue est traduit par le Mac.

![La fiche d'un titre](img/fiche-fr.jpg)

## Envoyer par câble USB

1. Branchez l'appareil. Liseuse : « Connecter » sur son écran. Android : écran déverrouillé, puis « Transfert de fichiers ».
2. Cochez les titres.
3. Cliquez sur « Envoyer à… ». Avec plusieurs appareils, la flèche voisine permet de choisir un autre appareil ou tous les appareils branchés.
4. Éjectez la liseuse.

La fenêtre Envois montre le téléchargement, la conversion et la copie. « Réessayer » relance un envoi en échec.

| Destination | Emplacement |
| --- | --- |
| Liseuse (disque USB) | dossier `mKOBO`, puis un sous-dossier par auteur |
| Android (MTP) | `Books/mKOBO`, et `Audiobooks/mKOBO` pour l'audio |
| Google Drive | le dossier choisi, puis un sous-dossier par auteur |

Sur Kobo, les EPUB sont convertis en KEPUB si `kepubify` est présent. Les livres audio y sont copiés au format MP3Z et lus au casque Bluetooth par un lecteur simple et non officiel ; éjectez la liseuse pour qu'elle les importe. PocketBook, Vivlio et Android reçoivent des pistes MP3. Tolino et les appareils génériques ne reçoivent pas de livres audio.

## Envoyer sans câble

Partage Wi-Fi : cochez des titres puis « Wi-Fi ». La liseuse et le Mac doivent être sur le même réseau. Ouvrez l'adresse affichée dans le navigateur de la liseuse et entrez le code à 4 chiffres (un code QR est aussi proposé). Dans KOReader ou PocketBook, ajoutez l'adresse suivie de `/opds` comme catalogue OPDS, avec le code comme mot de passe. Le partage s'arrête seul après 30 minutes.

Google Drive : « Copier sur Drive ». La première fois, choisissez un dossier synchronisé par Google Drive pour ordinateur.

## Mes appareils

![Mes appareils](img/device-fr.jpg)

Chaque appareil branché affiche ses formats, ses titres et sa place libre. Vous pouvez l'éjecter (disque USB) ou le renommer. La Kobo est la seule essayée sur un vrai appareil ; PocketBook, Vivlio, Tolino, Huion Note E, Boox et les autres Android ont des profils non essayés. Pour un appareil non reconnu, choisissez « Traiter comme » et le dossier des livres, puis « Utiliser cet appareil ».

## Composants

Dans Réglages, « Composants » propose kepubify (Kobo) et KOReader (lecteur pour Android). Rien n'est téléchargé sans votre accord, et l'empreinte de chaque fichier est contrôlée. KOReader est copié dans le dossier Download de l'appareil, où vous l'installez.

![Composants](img/comp-fr.jpg)

## Boutique Kobo

« Boutique Kobo (Rakuten) » ouvre la boutique dans l'appli. La session reste ouverte et l'identifiant peut être enregistré dans le Trousseau. Les achats arrivent sur la liseuse par votre compte Kobo. Un fichier téléchargé sans protection va dans Téléchargements et peut être envoyé sur la Kobo.

## Réglages

Thème (auto, clair, sombre), police très lisible, taille de l'interface (⌥ +, ⌥ −, ⌥ 0), présence (Dock, barre des menus ou les deux), dossiers, classement par auteur, nom « Auteur - Titre », conversion KEPUB, éjection après envoi, dossier Drive et mises à jour.

## Licence

MIT. Transfert USB : libmtp et libusb (LGPL 2.1). Soutien facultatif : https://github.com/sponsors/starbudweiser
