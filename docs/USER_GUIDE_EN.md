# mKOBO: user guide

Version 1.4.0, macOS 14 or later, Apple Silicon Mac.

mKOBO searches for free, legal books, comics and audiobooks, then sends them to your e-reader, your tablet or a Google Drive folder. It hosts no books. Public-domain rules vary by country, so check a title's status where you live.

![The main window](img/main-en.jpg)

## Search

Type a title, author or series. The tabs filter books, comics and audio. The menu next to the view switch and the sidebar filter by language (French, English, Spanish, Italian).

| Library | Content |
| --- | --- |
| Project Gutenberg | Public-domain EPUB books |
| Wikisource | Texts exported to EPUB, on search only |
| Internet Archive | Open-access EPUBs, no lending; comics from before 1931, on search only |
| LibriVox | Audiobooks read by volunteers |
| BEQ · Québec | EPUBs in French |
| Pepper&Carrot | David Revoy's comic (CC-BY 4.0), packed into CBZ when sent |

A title found in several places appears once. "Show more results", at the bottom of the gallery, loads the next page. The gallery has a thumbnail view and a list view.

## Pick

With thumbnails, click a cover to tick the title and click under the cover to open its details. In the list, click a row to tick it and the i button for details. The details panel shows the summary, the file to send, other editions and the source page. On macOS 15 or later, a summary written in another language is translated by the Mac.

![A title's details](img/fiche-en.jpg)

## Send over USB

1. Plug in the device. E-reader: "Connect" on its screen. Android: unlock it, then "File transfer".
2. Tick the titles.
3. Press "Send to…". With several devices, the arrow next to it picks another device or all connected devices.
4. Eject the e-reader.

The Transfers window shows download, conversion and copy. "Retry" restarts a failed transfer.

| Destination | Location |
| --- | --- |
| E-reader (USB disk) | `mKOBO` folder, then one subfolder per author |
| Android (MTP) | `Books/mKOBO`, and `Audiobooks/mKOBO` for audio |
| Google Drive | the chosen folder, then one subfolder per author |

On Kobo, EPUBs are converted to KEPUB when `kepubify` is available. Audiobooks are copied as MP3Z files and played over Bluetooth headphones by a basic, unofficial player; eject the e-reader so it imports them. PocketBook, Vivlio and Android receive MP3 tracks. Tolino and generic devices receive no audiobooks.

## Send without a cable

Wi-Fi sharing: tick titles, then press "Wi-Fi". The e-reader and the Mac must be on the same network. Open the address shown in the e-reader's browser and enter the 4-digit code (a QR code is also shown). In KOReader or PocketBook, add the address followed by `/opds` as an OPDS catalogue, with the code as password. Sharing stops by itself after 30 minutes.

Google Drive: press "Copy to Drive". The first time, choose a folder synced by Google Drive for desktop.

## My devices

![My devices](img/device-en.jpg)

Each connected device shows its formats, titles and free space. You can eject it (USB disk) or rename it. Only the Kobo has been tried on real hardware; PocketBook, Vivlio, Tolino, Huion Note E, Boox and other Android devices have untested profiles. For an unknown device, pick "Treat as" and the books folder, then "Use this device".

## Components

In Settings, "Components" offers kepubify (Kobo) and KOReader (a reader for Android). Nothing is downloaded without your consent, and each file's checksum is verified. KOReader is copied to the device's Download folder, where you install it.

![Components](img/comp-en.jpg)

## Kobo store

"Kobo store (Rakuten)" opens the store inside the app. You stay signed in, and the login can be saved in the Keychain. Purchases reach the e-reader through your Kobo account. An unprotected downloaded file goes to Downloads and can be sent to the Kobo.

## Settings

Theme (auto, light, dark), highly legible font, interface size (⌥ +, ⌥ −, ⌥ 0), presence (Dock, menu bar or both), folders, sorting by author, "Author - Title" names, KEPUB conversion, eject after sending, Drive folder and updates.

## License

MIT. USB transfer: libmtp and libusb (LGPL 2.1). Optional support: https://github.com/sponsors/starbudweiser
