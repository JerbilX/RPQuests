# Versionado SemVer y Regla de PRs en `dev`

- **Formato obligatorio:** `X.Y.Z` sin sufijo `-dev` en `RPQuest.txt`, `src/Constants.lua`, `README.md` y `README.es.md`.
- **Ejecución obligatoria en cada rama de PR (`feat/` o `fix/`) hacia `dev`:** Antes de commitear y pushear, ejecutar:
  ```bash
  ./scripts/bump-version.sh --only-if-packaged
  ```
  Esto incrementa `z` en `1` (`X.Y.Z` → `X.Y.(Z+1)`) si la rama modifica archivos empaquetados del addon (`RPQuest.lua`, `RPQuest.txt`, `Bindings.xml`, `src/`, `lang/`, `readme.txt`, `README.md`, `LICENSE`). El gate de CI en `.github/workflows/check.yml` falla si hay cambios empaquetados sin bump respecto a `origin/dev`.
- **Promoción `dev -> main`:** Usar `./scripts/bump-version.sh --release` para promover a `X.(Y+1).0` por defecto o `(X+1).0.0` si hay breaking changes en `<stable_tag>..HEAD`.
