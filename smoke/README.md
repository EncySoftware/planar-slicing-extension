# Smoke

`cura.ps1` checks the published extension the way a customer meets it, in a clean Windows Sandbox with the night ENCY:

1. the store installs Planar slicing from its link, `UserLocalization/*.po` in their subfolder;
2. after a restart a machine of ENCY's library with an additive tool offers the operation;
3. without UltiMaker Cura the operation says where to set the Cura path, and ENCY keeps running;
4. UltiMaker Cura 5.7.1 is installed from its GitHub release, checked by SHA-256 and signer;
5. the operation calculates a toolpath for a 20 mm cube.

It runs only under the ENCY Extension Store's smoke runner, which brings ENCY, its licence, a test account and the
store to install from:

```
python smokes/sandbox/sandbox_run.py cura --scenarios <this repository>/smoke --timeout 90
```

The runner takes this folder only as a clean checkout of a commit pushed to this repository: a pull request's branch
does not run beside the test account. The script names no host, account or machine; keep it that way.
