# winget

Les manifestes de Mixtape pour [winget](https://github.com/microsoft/winget-pkgs) sont dans
`manifests/g/gryzzz/Mixtape/<version>/` (schéma 1.10). GitHub Actions crée le dossier de
chaque nouvelle version tout seul, mais **la soumission à Microsoft se fait à la main** :

**Option 1 — wingetcreate (le plus simple, sur Windows)**

```powershell
winget install Microsoft.WingetCreate
wingetcreate submit --token <ton_token_GitHub> winget\manifests\g\gryzzz\Mixtape\<version>
```

(Le token GitHub a besoin du droit `public_repo`.) Pour les versions suivantes, une fois le
paquet accepté : `wingetcreate update gryzzz.Mixtape --version <X> --urls https://github.com/gryzzz/mixtape/releases/download/v<X>/Mixtape-Windows-Setup.exe --submit`.

**Option 2 — Pull request à la main**

1. Fork de `microsoft/winget-pkgs`.
2. Copie le dossier `manifests/g/gryzzz/Mixtape/<version>/` au même endroit dans le fork.
3. Vérifie : `winget validate --manifest manifests\g\gryzzz\Mixtape\<version>` puis
   `winget install --manifest manifests\g\gryzzz\Mixtape\<version>` (sur un PC de test).
4. Ouvre la pull request ; les robots de Microsoft testent l'installateur.

Une fois accepté : `winget install gryzzz.Mixtape`.

Note : l'installateur n'est pas signé ; SmartScreen peut alerter et la revue peut prendre
quelques jours.
