# planar-slicing-extension

Extension for ENCY 3 that adds the **Planar slicing** operation: an FDM toolpath calculated by CuraEngine, the slicer
of UltiMaker Cura (https://ultimaker.com/).

## Installation

1. Download and install UltiMaker Cura. Recommended version: 5.7.1
   (https://github.com/Ultimaker/Cura/releases/tag/5.7.1).
2. In ENCY, open **Start page → Extensions**, find **Planar slicing (CuraEngine)** and press **Install**.
3. Restart ENCY. The **Planar slicing** operation appears in the **Additive** section.

If the operation reports that Cura is not found, open its **Parameters** tab, expand **Set Cura path**, check
**Set path** and choose `CuraEngine.exe` in the Cura installation folder. The setup pages are in [docs](docs/index.md).

## Uninstallation

Open **Start page → Extensions**, find **Planar slicing (CuraEngine)** among the installed extensions, press
**Uninstall** and restart ENCY.

## Localization

The operation language is based on ENCY language, provided that this language is available in Cura. You can also
manually add translations by creating a file in the “UserLocalization” folder with the extension “*.po” and the
language name in the BCP 47 Code format (example en-US.po). The “UserLocalization” folder is in the folder where the
extension is installed.

## Building and publishing

See [ARCHITECTURE.md](ARCHITECTURE.md). In short: `commands/store.cmd` builds the folder the store publishes into
`out/store`, and a `v*` tag publishes the next version to the ENCY Extension Store through
`.github/workflows/publish-to-ency-store.yml`.

## License

GNU Affero General Public License v3, see [LICENSE](LICENSE).
