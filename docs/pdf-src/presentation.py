"""mKOBO, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Trouver des livres, des BD et des livres audio gratuits et légaux sur Mac, puis les envoyer sur sa liseuse ou sa tablette.",
         "Find free, legal books, comics and audiobooks on your Mac, then send them to your e-reader or tablet."))
d.toc()

# 1
d.opener("1", ("Pourquoi mKOBO", "Why mKOBO"),
         ("Les livres libres sont dispersés entre plusieurs bibliothèques, chacune avec son moteur de recherche. Les copier ensuite sur une liseuse se fait à la main. mKOBO réunit les deux.",
          "Free books are spread across several libraries, each with its own search. Copying them to an e-reader is then manual work. mKOBO does both in one place."),
         "search.jpg", ("Présentation", "Overview"))

d.add(title(("Présentation", "Overview"), ("Ce que fait mKOBO", "What mKOBO does")) +
      cards([("Une seule recherche", "Project Gutenberg, Wikisource, Internet Archive, LibriVox, la Bibliothèque électronique du Québec et Pepper&amp;Carrot répondent ensemble.",
              "One search", "Project Gutenberg, Wikisource, Internet Archive, LibriVox, the Bibliothèque électronique du Québec and Pepper&amp;Carrot answer together."),
             ("Plusieurs appareils", "Liseuses reconnues en disque USB, tablettes Android en MTP, partage Wi-Fi sans câble ou dossier Google Drive.",
              "Several devices", "E-readers that show up as a USB disk, Android tablets over MTP, cable-free Wi-Fi sharing or a Google Drive folder."),
             ("Rangement automatique", "Un dossier par auteur, des fichiers nommés « Auteur - Titre » et la conversion KEPUB pour Kobo quand kepubify est présent.",
              "Automatic filing", "One folder per author, files named “Author - Title”, and KEPUB conversion for Kobo when kepubify is available."),
             ("Aucun livre hébergé", "mKOBO interroge des bibliothèques publiques. Le domaine public varie selon les pays : vérifiez le statut d'un titre chez vous.",
              "No hosted books", "mKOBO queries public libraries. Public-domain rules vary by country, so check a title's status where you live.")]),
      ("Présentation", "Overview"))

d.add(title(("Découvrir", "Discover"), ("La galerie", "The gallery")) +
      shot("main", ("À gauche, les bibliothèques et le filtre de langue. Au centre, les résultats en vignettes. En bas, la barre d'envoi apparaît dès qu'un titre est coché.",
                    "Libraries and the language filter sit on the left, results in the centre. The send bar appears at the bottom as soon as you tick a title.")),
      ("Présentation", "Overview"))

# 2
d.opener("2", ("Comment ça marche", "How it works"),
         ("Chercher, cocher, envoyer.", "Search, tick, send."),
         "send.jpg", ("Fonctionnement", "How it works"), right=True)

d.add(title(("Fonctionnement", "How it works"), ("En quatre étapes", "In four steps")) +
      steps([("<b>Chercher.</b> Tapez un titre, un auteur ou une série, puis filtrez par type et par langue.",
              "<b>Search.</b> Type a title, author or series, then filter by type and language."),
             ("<b>Choisir.</b> Un clic sur la couverture coche le titre. Un clic sous la couverture ouvre sa fiche.",
              "<b>Pick.</b> Click a cover to tick the title. Click under the cover to open its details."),
             ("<b>Envoyer.</b> Vers l'appareil branché, tous les appareils, le partage Wi-Fi ou Google Drive.",
              "<b>Send.</b> To the connected device, to all devices, over Wi-Fi sharing or to Google Drive."),
             ("<b>Suivre.</b> La fenêtre Envois affiche le téléchargement, la conversion et la copie, avec un bouton Réessayer en cas d'échec.",
              "<b>Follow.</b> The Transfers window shows download, conversion and copy, with a Retry button if something fails.")]) +
      note(("Sur Kobo, les livres audio sont copiés au format MP3Z et lus au casque Bluetooth par un lecteur simple et non officiel. La Kobo ne lit officiellement que ceux de sa boutique.",
            "On Kobo, audiobooks are copied as MP3Z and played over Bluetooth headphones by a basic, unofficial player. Officially, a Kobo only plays audiobooks from its store.")),
      ("Fonctionnement", "How it works"))

d.add(title(("Appareils", "Devices"), ("Vos liseuses et tablettes", "Your e-readers and tablets")) +
      shot("device", ("Mes appareils : chaque appareil branché, sa place libre et les titres qu'il contient, puis le dossier Drive.",
                      "My devices: each connected device, its free space and titles, then the Drive folder.")),
      ("Appareils", "Devices"))

# 3
d.opener("3", ("En bref", "At a glance"),
         ("La fiche technique et les limites de mKOBO.", "Technical facts and the limits of mKOBO."),
         "devices.jpg", ("En bref", "At a glance"))

d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", "1.4.0 · licence MIT"], ["Version", "1.4.0 · MIT license"]),
             (["Système", "macOS 14 ou plus, Mac Apple Silicon"], ["System", "macOS 14 or later, Apple Silicon Mac"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Appareils", "Kobo (essayée). PocketBook, Vivlio, Tolino, Huion Note E, Boox et Android (profils non essayés)"], ["Devices", "Kobo (tested). PocketBook, Vivlio, Tolino, Huion Note E, Boox and Android (untested profiles)"]),
             (["Transfert USB", "disque, ou MTP avec libmtp et libusb (LGPL 2.1)"], ["USB transfer", "disk, or MTP with libmtp and libusb (LGPL 2.1)"])]) +
      h3(("Les limites", "Limits")) +
      bullets([("Les fichiers protégés (DRM) de la boutique ne peuvent pas être copiés d'ici.", "Protected (DRM) store files cannot be copied from here."),
               ("La traduction des résumés demande macOS 15 ou plus.", "Summary translation needs macOS 15 or later."),
               ("Les résultats dépendent de la disponibilité de chaque bibliothèque.", "Results depend on each library being available.")]),
      ("En bref", "At a glance"))

d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mKOBO fait partie du DESKTOP MAC TOOLKIT.", "mKOBO is part of the DESKTOP MAC TOOLKIT.") +
      text(["mKOBO est publié sous <b>licence MIT</b>, en l'état et sans garantie. Code source : <b>github.com/starbudweiser/mKOBO</b>."],
           ["mKOBO is released under the <b>MIT license</b>, as is and without warranty. Source code: <b>github.com/starbudweiser/mKOBO</b>."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif, aucune fonction bloquée. github.com/sponsors/starbudweiser",
            "<b>♥ Support the project</b>: optional, no feature locked. github.com/sponsors/starbudweiser")) +
      stats([("6", ("bibliothèques", "libraries")), ("4", ("langues", "languages")), ("30<small> min</small>", ("de partage Wi-Fi", "of Wi-Fi sharing")), ("1.4.0", ("version décrite ici", "version described here"))]),
      ("Licence", "License"))
