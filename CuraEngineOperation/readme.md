# Planar slicing (CuraEngine)

Adds the **Planar slicing** operation to ENCY: an FDM toolpath for 3D printing, calculated by CuraEngine, the slicer
of UltiMaker Cura. Printers, materials, profiles and every slicing parameter come from the Cura installed on the same
computer, so the settings you know from Cura work here too.

## What you need

- ENCY 3.
- UltiMaker Cura installed on the same computer. Recommended version: 5.7.1, from
  [UltiMaker Cura releases](https://github.com/Ultimaker/Cura/releases/tag/5.7.1).

## Getting started

1. Install UltiMaker Cura.
2. Install this extension from **Start page → Extensions** and restart ENCY.
3. Open a project and add the **Planar slicing** operation from the **Additive** section.
4. Pick the printer, material and profile in the operation parameters and calculate.

The extension finds an installed Cura by itself. If it does not, adding the operation shows
*"Cura not found installed. Set path to CuraEngine.exe manually"*. Then open the operation's **Parameters** tab,
expand **Set Cura path**, check **Set path** and choose `CuraEngine.exe` in the Cura installation folder, for example
`C:\Program Files\UltiMaker Cura 5.7.1\CuraEngine.exe`. The path is remembered for the next operations.

See the documentation pages of this extension for details.

## License

The extension and its CuraEngine bridge are free and open source under the GNU Affero General Public License v3.
Source code: [EncySoftware/planar-slicing-extension](https://github.com/EncySoftware/planar-slicing-extension).
UltiMaker Cura and CuraEngine are the work of UltiMaker and are installed separately.
