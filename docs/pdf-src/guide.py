"""mKOBO, document « Guide d'utilisation » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide d'utilisation", "User Guide"), "cover-guide.jpg")
d.cover(("Chercher des livres libres, les envoyer sur vos appareils et régler mKOBO.",
         "Search free books, send them to your devices and set up mKOBO."))
d.toc()

# 1
d.opener("1", ("Chercher et choisir", "Search and pick"),
         ("La fenêtre principale, les filtres et la fiche d'un titre.", "The main window, the filters and a title's details."),
         "search.jpg", ("Découvrir", "Discover"))

d.add(title(("Découvrir", "Discover"), ("La fenêtre principale", "The main window")) +
      shot_marked("main", [(24, 3.5), (21.5, 31), (47.5, 13), (84, 13), (26, 19), (40, 92)],
                  [("Recherche : titre, auteur ou série.", "Search: title, author or series."),
                   ("Bibliothèques interrogées, avec le nombre de résultats. Décochez celles que vous ne voulez pas.", "Libraries searched, with result counts. Untick the ones you don't want."),
                   ("Filtre par type : livres, BD, audio.", "Type filter: books, comics, audio."),
                   ("Langue des résultats, vignettes ou liste.", "Result language, thumbnails or list."),
                   ("Cliquez sur une couverture pour cocher le titre.", "Click a cover to tick the title."),
                   ("Barre d'envoi.", "Send bar.")]),
      ("Découvrir", "Discover"))

d.add(title(("Bibliothèques", "Libraries"), ("Ce que chacune apporte", "What each one offers")) +
      table((["Bibliothèque", "Contenu"], ["Library", "Content"]),
            [(["Project Gutenberg", "Livres EPUB du domaine public"], ["Project Gutenberg", "Public-domain EPUB books"]),
             (["Wikisource", "Textes exportés en EPUB, sur recherche seulement"], ["Wikisource", "Texts exported to EPUB, on search only"]),
             (["Internet Archive", "EPUB en accès libre, hors prêt. BD d'avant 1931, sur recherche seulement"], ["Internet Archive", "Open-access EPUBs, no lending. Comics from before 1931, on search only"]),
             (["LibriVox", "Livres audio lus par des bénévoles"], ["LibriVox", "Audiobooks read by volunteers"]),
             (["BEQ · Québec", "EPUB en français"], ["BEQ · Québec", "EPUBs in French"]),
             (["Pepper&amp;Carrot", "BD de David Revoy, licence CC-BY 4.0, assemblée en CBZ à l'envoi"], ["Pepper&amp;Carrot", "David Revoy's comic, CC-BY 4.0, packed into CBZ when sent"])]) +
      note(("Un même titre trouvé à plusieurs endroits n'apparaît qu'une fois. Les autres éditions sont listées dans sa fiche. « Afficher plus de résultats », en bas de la galerie, charge la page suivante.",
            "A title found in several places appears once, with the other editions listed in its details. “Show more results”, at the bottom of the gallery, loads the next page.")),
      ("Découvrir", "Discover"))

d.add(title(("Liste", "List"), ("La vue en liste", "The list view")) +
      shot("list", ("Une ligne par titre, avec type, format, langue et compatibilité. Le bouton i ouvre la fiche.",
                    "One row per title, with type, format, language and compatibility. The i button opens the details.")),
      ("Découvrir", "Discover"))

d.add(title(("Fiche", "Details"), ("La fiche d'un titre", "A title's details")) +
      shot("fiche", ("Résumé, fichier à envoyer, autres éditions gratuites et lien vers la page source. Sous macOS 15 ou plus, un résumé écrit dans une autre langue est traduit par le Mac.",
                     "Summary, file to send, other free editions and a link to the source page. On macOS 15 or later, a summary in another language is translated by the Mac.")),
      ("Découvrir", "Discover"))

# 2
d.opener("2", ("Envoyer", "Send"),
         ("Câble USB, Wi-Fi ou Google Drive.", "USB cable, Wi-Fi or Google Drive."),
         "send.jpg", ("Envoyer", "Send"), right=True)

d.add(title(("Envoyer", "Send"), ("Par câble USB", "Over a USB cable")) +
      steps([("<b>Brancher.</b> Liseuse : câble USB, puis « Connecter » sur l'écran. Android : écran déverrouillé, puis « Transfert de fichiers » dans la notification USB.",
              "<b>Plug in.</b> E-reader: USB cable, then “Connect” on its screen. Android: unlock it, then pick “File transfer” in the USB notification."),
             ("<b>Cocher</b> les titres.", "<b>Tick</b> the titles."),
             ("<b>Envoyer.</b> Le bouton bleu vise le dernier appareil utilisé. Avec plusieurs appareils, la flèche voisine choisit un autre appareil ou tous les appareils branchés.",
              "<b>Send.</b> The blue button targets the last device used. With several devices, the arrow next to it picks another device or all connected devices."),
             ("<b>Éjecter</b> la liseuse avant de la débrancher. C'est aussi à ce moment qu'une Kobo importe les livres audio.",
              "<b>Eject</b> the e-reader before unplugging it. That is also when a Kobo imports audiobooks.")]) +
      note(("La fenêtre Envois montre chaque étape : télécharger, convertir, copier. Un envoi en échec se relance avec Réessayer.",
            "The Transfers window shows each step: download, convert, copy. Use Retry on a failed transfer.")),
      ("Envoyer", "Send"))

d.add(title(("Rangement", "Filing"), ("Où vont les fichiers", "Where files go")) +
      table((["Destination", "Emplacement"], ["Destination", "Location"]),
            [(["Liseuse (disque USB)", "dossier mKOBO, puis un sous-dossier par auteur"], ["E-reader (USB disk)", "mKOBO folder, then one subfolder per author"]),
             (["Android (MTP)", "Books/mKOBO, et Audiobooks/mKOBO pour l'audio"], ["Android (MTP)", "Books/mKOBO, and Audiobooks/mKOBO for audio"]),
             (["Google Drive", "le dossier choisi, puis un sous-dossier par auteur"], ["Google Drive", "the chosen folder, then one subfolder per author"])]) +
      h3(("Formats", "Formats")) +
      bullets([("Kobo : EPUB converti en KEPUB si kepubify est présent. Les livres audio deviennent des fichiers MP3Z, sans accents dans les noms.", "Kobo: EPUB converted to KEPUB when kepubify is available. Audiobooks become MP3Z files, with accents removed from names."),
               ("PocketBook, Vivlio, Android : les livres audio sont copiés piste par piste en MP3.", "PocketBook, Vivlio, Android: audiobooks are copied as separate MP3 tracks."),
               ("Tolino et appareil générique : pas de livres audio.", "Tolino and generic devices: no audiobooks.")]),
      ("Envoyer", "Send"))

d.add(title(("Sans câble", "No cable"), ("Partage Wi-Fi et Google Drive", "Wi-Fi sharing and Google Drive")) +
      h3(("Partage Wi-Fi", "Wi-Fi sharing")) +
      steps([("Cochez des titres, puis « Wi-Fi » dans la barre d'envoi.", "Tick titles, then press “Wi-Fi” in the send bar."),
             ("Sur la liseuse, ouvrez l'adresse affichée dans son navigateur et entrez le code à 4 chiffres. Un code QR est aussi proposé.", "On the e-reader, open the address shown in its browser and enter the 4-digit code. A QR code is also shown."),
             ("Dans KOReader ou PocketBook, ajoutez l'adresse suivie de /opds comme catalogue OPDS. Le mot de passe est le code.", "In KOReader or PocketBook, add the address followed by /opds as an OPDS catalogue. The password is the code.")]) +
      note(("Le partage reste sur le réseau local, ne sert que les titres choisis et s'arrête seul après 30 minutes.",
            "Sharing stays on the local network, serves only the titles you picked and stops by itself after 30 minutes.")) +
      h3(("Google Drive", "Google Drive")) +
      text("Cliquez sur « Copier sur Drive ». La première fois, choisissez un dossier synchronisé par Google Drive pour ordinateur.",
           "Press “Copy to Drive”. The first time, choose a folder synced by Google Drive for desktop."),
      ("Envoyer", "Send"))

# 3
d.opener("3", ("Appareils", "Devices"),
         ("Profils, appareils inconnus et composants facultatifs.", "Profiles, unknown devices and optional components."),
         "devices.jpg", ("Appareils", "Devices"))

d.add(title(("Appareils", "Devices"), ("Mes appareils", "My devices")) +
      shot_marked("device", [(33, 9), (83, 10), (30, 30), (42, 47), (42, 65)],
                  [("Appareil reconnu, avec ses formats, ses titres et la place libre.", "Recognised device, with formats, titles and free space."),
                   ("Éjecter ou renommer (un surnom par appareil).", "Eject or rename (one nickname per device)."),
                   ("Tablette Android. « Profil non vérifié » : pas encore essayé sur un vrai appareil.", "Android tablet. “Untested profile” means not yet tried on real hardware."),
                   ("Titres présents sur l'appareil.", "Titles on the device."),
                   ("Contenu du dossier Google Drive.", "Contents of the Google Drive folder.")]),
      ("Appareils", "Devices"))

d.add(title(("Profils", "Profiles"), ("Appareils pris en charge", "Supported devices")) +
      table((["Appareil", "Liaison et état"], ["Device", "Link and status"]),
            [(["Kobo", "disque USB, essayée"], ["Kobo", "USB disk, tested"]),
             (["PocketBook, Vivlio, Tolino", "disque USB, non essayés"], ["PocketBook, Vivlio, Tolino", "USB disk, untested"]),
             (["Huion Note E, Boox, autre Android", "MTP, non essayés"], ["Huion Note E, Boox, other Android", "MTP, untested"]),
             (["Appareil non reconnu", "choisissez « Traiter comme », le dossier des livres, puis « Utiliser cet appareil »"], ["Unknown device", "pick “Treat as” and the books folder, then “Use this device”"])]) +
      note(("Si un appareil Android est marqué en attente, déverrouillez-le, choisissez « Transfert de fichiers » et quittez les autres applis de transfert Android sur le Mac.",
            "If an Android device shows as waiting, unlock it, choose “File transfer” and quit other Android transfer apps on the Mac.")),
      ("Appareils", "Devices"))

d.add(title(("Composants", "Components"), ("kepubify et KOReader", "kepubify and KOReader")) +
      shot("comp", ("Réglages, puis Composants. Rien n'est téléchargé sans votre accord ; chaque fichier vient de la version officielle et son empreinte est contrôlée. KOReader est copié dans Download : ouvrez-le sur l'appareil pour l'installer.",
                    "Settings, then Components. Nothing is downloaded without your consent; each file comes from the official release and its checksum is verified. KOReader is copied to Download: open it on the device to install it.")),
      ("Appareils", "Devices"))

# 4
d.opener("4", ("Boutique et réglages", "Store and settings"),
         ("La boutique Kobo intégrée et les préférences.", "The built-in Kobo store and the preferences."),
         "wifi.jpg", ("Réglages", "Settings"), right=True)

d.add(title(("Boutique", "Store"), ("La boutique Kobo", "The Kobo store")) +
      bullets([("Le bouton « Boutique Kobo (Rakuten) » ouvre la boutique dans un tiroir de l'appli, avec la recherche en cours.", "The “Kobo store (Rakuten)” button opens the store in a drawer inside the app, with your current search."),
               ("La session reste ouverte. L'identifiant peut être enregistré dans le Trousseau, si vous l'acceptez.", "You stay signed in. The login can be saved in the Keychain if you agree."),
               ("Les achats arrivent sur la liseuse par votre compte Kobo, en Wi-Fi.", "Purchases reach the e-reader through your Kobo account over Wi-Fi."),
               ("Un fichier téléchargé sans protection va dans Téléchargements et peut être envoyé sur la Kobo.", "An unprotected downloaded file goes to Downloads and can be sent to the Kobo.")]),
      ("Boutique", "Store"))

d.add(title(("Réglages", "Settings"), ("Préférences", "Preferences")) +
      table((["Réglage", "Effet"], ["Setting", "Effect"]),
            [(["Thème", "Auto, Clair ou Sombre"], ["Theme", "Auto, Light or Dark"]),
             (["Police très lisible", "Atkinson Hyperlegible Next"], ["Highly legible font", "Atkinson Hyperlegible Next"]),
             (["Taille de l'interface", "aussi avec ⌥ +, ⌥ − et ⌥ 0"], ["Interface size", "also with ⌥ +, ⌥ − and ⌥ 0"]),
             (["Présence", "Dock, barre des menus ou les deux"], ["Presence", "Dock, menu bar or both"]),
             (["Liseuses", "dossier, classement par auteur, nom « Auteur - Titre », KEPUB, éjection après envoi"], ["E-readers", "folder, sorting by author, “Author - Title” names, KEPUB, eject after sending"]),
             (["Android et Drive", "dossier sur l'appareil, dossier de dépôt Drive"], ["Android and Drive", "folder on the device, Drive drop folder"]),
             (["Mises à jour", "installation automatique ou recherche immédiate"], ["Updates", "automatic install or check now"])]) +
      note(("Avec l'icône dans la barre des menus, un clic montre ou masque la fenêtre et un clic droit ouvre le menu.",
            "With the menu bar icon, click to show or hide the window and right-click to open the menu.")),
      ("Réglages", "Settings"))

d.chapter("5", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mKOBO fait partie du DESKTOP MAC TOOLKIT.", "mKOBO is part of the DESKTOP MAC TOOLKIT.") +
      text(["Licence <b>MIT</b>, sans garantie. Code source : <b>github.com/starbudweiser/mKOBO</b>. Transfert USB : libmtp et libusb (LGPL 2.1)."],
           ["<b>MIT</b> license, without warranty. Source code: <b>github.com/starbudweiser/mKOBO</b>. USB transfer: libmtp and libusb (LGPL 2.1)."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif. github.com/sponsors/starbudweiser",
            "<b>♥ Support the project</b>: optional. github.com/sponsors/starbudweiser")),
      ("Licence", "License"))
