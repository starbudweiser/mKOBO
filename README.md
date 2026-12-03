# mKOBO

## About

mKOBO finds free, legal books, comics and audiobooks (public domain and free licences) and sends them over USB to your Kobo e-reader or to a Huion Note E tablet, or to a Google Drive folder. Results show as thumbnails or a list. Filter them by type and language, pick titles and send them. mKOBO is part of the DESKTOP MAC TOOLKIT.

mKOBO hosts no books. It searches Project Gutenberg, Wikisource, Internet Archive, LibriVox, the Bibliothèque électronique du Québec and Pepper&Carrot, and opens the Kobo store in a built-in browser. Public-domain rules vary by country, so check a title's status where you live.

Kobo officially plays only audiobooks bought from its store. mKOBO copies free ones to the e-reader as MP3Z files, which a basic, unofficial player reads over Bluetooth headphones. It can also copy them to Google Drive for your phone.

The Huion Note E runs Android, which macOS does not mount as a disk, so mKOBO talks to it over MTP with the bundled libmtp and libusb libraries (LGPL 2.1). Plug it in, unlock it and pick "File transfer" in the USB notification. Books and comics go to `Books/mKOBO`, audiobooks to `Audiobooks/mKOBO`. The tablet has no built-in reader, so install a reading app on it. This path has not yet been tried on a real Note E.

## Utilisation

Interface en français, anglais, espagnol et italien (langue du Mac). Branche la Kobo (USB-C, « Connecter »), choisis tes titres, « Envoyer à la Kobo » ou « Copier sur Drive ». Pour la Huion Note E : câble USB-C, écran déverrouillé, « Transfert de fichiers », puis « Envoyer à la tablette » (pas encore essayé sur l'appareil réel). Le dossier Google Drive se choisit dans les réglages. Après la copie d'un livre audio, éjecte la liseuse pour qu'elle l'importe : il apparaît sous le nom du fichier. Pour convertir les EPUB en KEPUB (pagination et statistiques Kobo) : `brew install kepubify`.

```bash
DEV=1 NO_INSTALL=1 ./build_app.sh   # édition de développement
./build_app.sh                       # compile, signe et installe
```

La compilation télécharge une fois libusb 1.0.30 et libmtp 1.1.23 depuis leurs sources officielles (`tools/build_libs.sh`, empreintes contrôlées).

## Support / Soutenir

Facultatif : https://github.com/sponsors/starbudweiser
