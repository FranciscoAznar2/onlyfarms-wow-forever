# Cómo se publica

## Una sola vez

1. **CurseForge**: crea el proyecto en [authors.curseforge.com](https://authors.curseforge.com) con los textos de [CURSEFORGE.md](CURSEFORGE.md) y la imagen `docs/avatar-400.png`.
2. Copia el **Project ID** de la página del proyecto. En GitHub, *Settings → Secrets and variables → Actions → Variables*, crea `CF_PROJECT_ID` con ese número.
3. Genera un token en [CurseForge, API tokens](https://authors.curseforge.com/#/settings/api-tokens). En la pestaña *Secrets* de la misma página de GitHub, crea `CF_API_TOKEN`. No lo pegues en ningún otro sitio.
4. **Imagen del repositorio**: *Settings → General → Social preview*, sube `docs/social-1280x640.png`. WowUp la usa como icono.
5. **Etiquetas del repositorio** (*About → Topics*): `wow-addon`, `wow-forever`, `roleplay`.
6. **WowUp Hub**: después de la primera versión, rellena el formulario enlazado en [wowup.io/guide/wowup/hub](https://wowup.io/guide/wowup/hub).

Sin los pasos 1 a 3, la versión sale solo en GitHub.

## Cada versión

1. Añade los cambios a `CHANGELOG.md`.
2. Sube los cambios y una etiqueta:

   ```
   git tag v0.11.2-beta
   git push origin main v0.11.2-beta
   ```

Con `beta` o `alpha` en la etiqueta sale como prueba. Sin ellas, como versión estable.

GitHub crea el zip del addon, adjunta el revelador a la release y sube a CurseForge **solo el addon**: CurseForge no admite `.bat` ni otros ejecutables.
