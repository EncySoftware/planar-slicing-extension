# Architecture

## Project structure

```
planar-slicing-extension/
├── CuraConnectionInterface/   IDL definition → .NET COM interop assembly (MIDL + tlbimp)
├── CuraEngineConnection/      Native C++ DLL — socket communication with CuraEngine process
├── CuraEngineNetWrapper/      C# wrapper — loads the native DLL at runtime via LoadLibrary
├── CuraEngineParametersLibrary/ C# — parses Cura JSON parameter definitions
├── CuraEngineOperation/       C# — main ENCY extension entry point; produces the store folder out/store
├── docs/                      Extension documentation shown on the store card
├── CuraEngineConnectionTest/  C# — integration test harness
├── resources/                 Pre-built native binaries tracked in git LFS (see below)
└── .stbuild/                  Nuke-based build system (EncySoftware.BuildSystem)
```

---

## Toolchains

| Component | Toolchain | Built in CI |
|---|---|---|
| `CuraConnectionInterface.dll` | MIDL + tlbimp (Windows SDK) | **Yes** — Windows SDK tools are available on `windows-latest` |
| `CuraConnectionInterface.bpl` | Delphi 23.0 | No — Delphi is not available on GitHub Actions; `.bpl` is not required for the extension |
| `CuraEngineConnection.dll` | C++ / Conan 1.x / CMake + MSVC | No — see note below |
| `CuraEngineNetWrapper.dll` | .NET 10 / MSBuild | Yes |
| `CuraEngineParametersLibrary.dll` | .NET 10 / MSBuild | Yes |
| `CuraEngineOperation.dll` | .NET 10 / MSBuild | Yes |

### CuraConnectionInterface.dll — built in CI

`CuraConnectionInterface.idl` is compiled in two steps using Windows SDK tools that ship with
`windows-latest`:

1. `midl.exe` — compiles the IDL file into a `.tlb` type library.
2. `tlbimp.exe` — generates a .NET COM interop assembly (`CuraConnectionInterface.dll`).

The Delphi `.bpl` (Delphi package for the ENCY native side) is **not built in CI**. Delphi 23.0 is
not available on GitHub Actions and the `.bpl` is not required for the NuGet extension package.
Rebuild the `.bpl` locally and deploy it separately when needed.

### Why CuraEngineConnection.dll is not built in CI

`CuraEngineConnection.dll` is a C++ shared library that uses the full CuraEngine conan recipe
(originally from Ultimaker). Its dependency graph makes automated CI builds impractical:

- Requires **Conan 1.x** (`>=1.58.0 <2.0.0`). Conan 2.x is a breaking change and cannot be used.
- Pulls in a large dependency tree: `boost/1.82.0`, `protobuf/3.21.12`, `arcus`, `clipper`,
  `openssl/3.2.0`, `spdlog`, `fmt`, `range-v3`, `zlib`, and others.
- Several packages (e.g. `clipper/6.4.2@ultimaker/stable`, `mapbox-wagyu@ultimaker/stable`,
  `standardprojectsettings@ultimaker/stable`) require a custom Conan remote to be registered.
- Without a populated Conan cache, `--build=missing` triggers full source builds of all
  dependencies. First-run build time is **30–60 minutes**.
- The resulting binary is sensitive to the exact MSVC version on the runner, which can change
  between GitHub Actions image updates.

**Decision**: `CuraEngineConnection.dll` is stored in `resources/` as a pre-built binary tracked
via **git LFS**. Developers update it manually after rebuilding locally.

---

## resources/ folder (git LFS)

Files in `resources/` are binary assets that cannot be produced by the CI toolchain.
All `.dll` files are stored through git LFS (`.gitattributes`: `*.dll filter=lfs`).

| File | Description | When to update |
|---|---|---|
| `CuraEngineConnection.dll` | Native C++ socket bridge to CuraEngine | After modifying `CuraEngineConnection/` sources and rebuilding with Conan/CMake |
| `UltimakerCuraPlugin_icon.png` | UI icon | When the icon changes |
| `UserLocalization/en-US.po` | English UI strings | When adding or changing UI text |
| `UserLocalization/ru_RU.po` | Russian UI strings | When adding or changing UI text |

`CuraConnectionInterface.dll` is **not** stored here — it is generated during the build by the IDL
step (MIDL + tlbimp) and placed in `$(OutDir)`.

---

## Store package: EncySoftware.CuraEngineOperation

ENCY loads the extension by reading `CuraEngineOperation.settings.json`, which points to
`${extensionJsonFolder}\CuraEngineOperation.dll`. The extension reads everything else next to that dll: the operation
description `CuraEngineToolpath_ExtOp.xml` and its icons, `CuraSettings.json`, the native `CuraEngineConnection.dll`
and the translations in `UserLocalization/`.

The extension is published to the ENCY Extension Store. A build with `EncyStoreFolder=true` (`commands/store.cmd`, the
publish workflow) leaves the folder to publish in `out/store` (target `StoreFolder` of `CuraEngineOperation.csproj`); a
missing file or a Git LFS pointer in place of `CuraEngineConnection.dll` fails it. The store packs the package from the
folder and installs it as it is:

| `out/store` | Files |
|---|---|
| top | `CuraEngineOperation.dll`, `CuraEngineNetWrapper.dll`, `CuraEngineParametersLibrary.dll` with their pdb |
| top | `CuraConnectionInterface.dll` (IDL step), `NCalc.dll`, `Antlr4.Runtime.Standard.dll` |
| top | `CuraEngineConnection.dll` from `resources/` (git LFS, C++ / Conan) |
| top | `CuraEngineOperation.settings.json`, `CuraEngineToolpath_ExtOp.xml`, `CuraSettings.json`, both icons |
| top | `package.info.json` (package id, SDK, category, tags) and `readme.md` (the store card) |
| `UserLocalization/` | `en-US.po`, `ru_RU.po` |
| `docs/` | the extension's documentation pages, shown by the store and not installed |

The shared `OutDir` (`CuraEngineConnection/build/<Configuration>`) also holds the other projects and the IDL step's
leftovers, so it is never published as it is.

### The SDK pin

`EncySoftware.CAMAPI.SDK.Net` is pinned exactly (`[3.0.6]`) in every project, and `sdkVersion` in
`CuraEngineOperation/package.info.json` names the same version. The store derives the minimal ENCY version from it;
an extension built against an SDK newer than the installed ENCY does not load. Raise both together, and never above
`registrableSdk` of `https://apps.encycam.com/api/sdk`: the store refuses such a version at publish.

### No runtime NuGet dependencies

Every build-time package reference is `PrivateAssets="all"`: CAMAPI assemblies are provided by the ENCY host process,
and the NCalcSync dlls travel in the store folder. A new `PackageReference` follows the same rule, and its output dll is
added to the `StoreFolder` target.

---

## Build system

The build system is **Nuke** (`Nuke.Common`) extended by **EncySoftware.BuildSystem**.
Entry point: `.stbuild/build.cmd` → `build.ps1` → bootstraps and runs `stbuild.exe`.

### Targets

| Target | Depends on | Description |
|---|---|---|
| `Restore` | `SetBuildInfo` | Restores NuGet dependencies for all C# projects |
| `Compile` | `SetBuildInfo` | Full build: IDL (MIDL + tlbimp) + C++ (Conan/CMake) + C# |
| `CompileDotnet` | `SetBuildInfo` | IDL + C# only — used by CI (no Conan required); leaves `out/store` |
| `Clean` | `SetBuildInfo` | Remove all build artifacts |

`commands/store.cmd` runs `CompileDotnet` in `Release_x64` with `EncyStoreFolder=true`.

### NuGet feeds

Restore uses nuget.org and `https://nexus.encycam.com/repository/master/index.json` (public; hosts `EncySoftware.*`
packages).

---

## CI pipeline

`.github/workflows/publish-to-ency-store.yml` runs on `windows-latest` on a `v*` tag or by hand on `v3/main`:

```
checkout (lfs: true)          ← resources/CuraEngineConnection.dll from LFS
  ↓
version: the tag, the input, or the next patch after the latest tag, never below package.info.json
  ↓
build.cmd --Target CompileDotnet --Variant Release_x64 --ForceBuild true   (EncyStoreFolder=true)
  ├─ midl.exe + tlbimp.exe → CuraConnectionInterface.dll
  └─ dotnet build → out/store
  ↓
EncySoftware/publish-extension-action@v1 (folder: out/store, version)
  └─ the store packs the folder, stamps the version into package.info.json and publishes it on the card
  ↓
a manual run tags the commit
```

The repository is the card's trusted publisher: the run proves itself with its GitHub OIDC token and needs no secret.
Only a tag push or a manual run on `v3/main` publishes; nothing a pull request runs gets the token, and the workflow
never gets a `pull_request_target` trigger.
