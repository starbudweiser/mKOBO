# mKOBO

## About

mKOBO finds free, legal books, comics and audiobooks (public domain and free licences) and sends them to your e-readers and tablets over USB or Wi-Fi, or to a Google Drive folder. Results show as thumbnails or a list. Filter them by type and language, pick titles and send them. mKOBO is part of the DESKTOP MAC TOOLKIT.

mKOBO hosts no books. It searches Project Gutenberg, Wikisource, Internet Archive, LibriVox, the Bibliothèque électronique du Québec and Pepper&Carrot, and opens the Kobo store in a built-in browser. Public-domain rules vary by country, so check a title's status where you live.

Kobo officially plays only audiobooks bought from its store. mKOBO copies free ones to the e-reader as MP3Z files, which a basic, unofficial player reads over Bluetooth headphones. It can also copy them to Google Drive for your phone.

mKOBO recognises the devices plugged in over USB and handles several at once. Each family has a profile that says where books go and which formats it reads:

- E-readers that show up as a disk: Kobo (tested), PocketBook, Vivlio, Tolino (untested).
- Android devices over MTP, through the bundled libmtp and libusb libraries (LGPL 2.1): Huion Note E, Boox and other Android tablets (untested). Unlock the device and pick "File transfer" in the USB notification.
- An unknown device that looks like an e-reader can still be used with a generic profile and a folder you choose.

Without a cable, Wi-Fi sharing serves the selected titles on the local network for 30 minutes, protected by a code: open the address in the e-reader's browser, or add it as an OPDS catalogue in KOReader or PocketBook. On request, mKOBO downloads the tools some devices need from their official releases, with a checksum check: kepubify for Kobo, and KOReader for Android tablets that have no reader of their own.

## Utilisation

Interface en français, anglais, espagnol et italien (langue du Mac). Branche la Kobo (USB-C, « Connecter »), choisis tes titres, « Envoyer à la Kobo » ou « Copier sur Drive ». Les autres liseuses et les tablettes Android se branchent de la même façon (Android : écran déverrouillé, « Transfert de fichiers ») ; sans câble, bouton « Wi-Fi ». Le dossier Google Drive se choisit dans les réglages. Après la copie d'un livre audio, éjecte la liseuse pour qu'elle l'importe : il apparaît sous le nom du fichier. Pour convertir les EPUB en KEPUB (pagination et statistiques Kobo) : `brew install kepubify`.

```bash
DEV=1 NO_INSTALL=1 ./build_app.sh   # édition de développement
./build_app.sh                       # compile, signe et installe
```

La compilation télécharge une fois libusb 1.0.30 et libmtp 1.1.23 depuis leurs sources officielles (`tools/build_libs.sh`, empreintes contrôlées).

## Support / Soutenir

Facultatif : https://github.com/sponsors/starbudweiser
