# mKOBO

## About

mKOBO finds free, legal books, comics and audiobooks (public domain and free licences) and sends them to your Kobo e-reader over USB, or to a Google Drive folder the e-reader can read. Results show as thumbnails or a list. Filter them by type and language, pick titles and send them. mKOBO is part of the DESKTOP MAC TOOLKIT.

mKOBO hosts no books. It searches Project Gutenberg, Wikisource, Internet Archive, LibriVox, the Bibliothèque électronique du Québec and Pepper&Carrot, and opens the Kobo store in a built-in browser. Public-domain rules vary by country, so check a title's status where you live.

Kobo officially plays only audiobooks bought from its store. mKOBO copies free ones to the e-reader as MP3Z files, which a basic, unofficial player reads over Bluetooth headphones. It can also copy them to Google Drive for your phone.

## Utilisation

Interface en français, anglais, espagnol et italien (langue du Mac). Branche la Kobo (USB-C, « Connecter »), choisis tes titres, « Envoyer à la Kobo » ou « Copier sur Drive ». Le dossier Google Drive se choisit dans les réglages. Après la copie d'un livre audio, éjecte la liseuse pour qu'elle l'importe : il apparaît sous le nom du fichier. Pour convertir les EPUB en KEPUB (pagination et statistiques Kobo) : `brew install kepubify`.

```bash
DEV=1 NO_INSTALL=1 ./build_app.sh   # édition de développement
./build_app.sh                       # compile, signe et installe
```

## Support / Soutenir

Facultatif : https://github.com/sponsors/starbudweiser
