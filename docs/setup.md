# Setting up

## 1. Install UltiMaker Cura

Download UltiMaker Cura from [UltiMaker Cura releases](https://github.com/Ultimaker/Cura/releases) and install it.
The extension is tested with **Cura 5.7.1**. Cura does not have to run: the operation starts its CuraEngine itself.

## 2. Install the extension

1. In ENCY, open **Start page → Extensions**.
2. Find **Planar slicing (CuraEngine)** and press **Install**.
3. Restart ENCY.

After the restart the **Planar slicing** operation is in the **Additive** section of the operations list.

## 3. Point the operation at Cura

The extension looks for an installed Cura through the file associations Cura registers in Windows. When it finds
one, there is nothing to set.

When it does not, adding the operation shows:

> Cura not found installed. Set path to CuraEngine.exe manually.
> Parameters tab -> Set Cura path

Set the path once:

1. Open the operation's **Parameters** tab.
2. Expand **Set Cura path** and check **Set path**.
3. In **Path to CuraEngine.exe**, choose `CuraEngine.exe` in the Cura installation folder, for example
   `C:\Program Files\UltiMaker Cura 5.7.1\CuraEngine.exe`.

The extension keeps the path in `CuraSettings.json` in its own folder, so new operations use it too. To use another
Cura later, change the path the same way.

## Removing the extension

Open **Start page → Extensions**, find **Planar slicing (CuraEngine)** among the installed extensions and press
**Uninstall**, then restart ENCY. Cura stays installed.
