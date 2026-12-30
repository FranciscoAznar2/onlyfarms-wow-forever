<p align="center"><img src=".previews/01-logo.png" width="180" alt="Logo de OnlyFarms"></p>

# OnlyFarms

Addon de humor para roleplayers de **WoW Forever**. Un móvil dentro del juego con perfiles, galerías de fotos y encargos: esa foto con tres gnomos y una elfa sin armadura delante del último jefe de Hyjal ya tiene dónde publicarse.

*In-game phone parody for WoW Forever roleplayers: profiles, screenshot galleries and photo requests. Available in English, Spanish, French, German and Russian.*

> **Versión beta.** Se ha probado sobre todo en simulador. Si algo falla, abre una [incidencia](../../issues).

![Perfil, publicar una foto y encargar otra](.previews/02-movil.png)

## Qué hace

- **Perfil** cerrado, privado o público, con fotos gratis y fotos solo para quien tú aceptes.
- **Cámara** que oculta la interfaz, con poses, temporizador y encuadre cuadrado.
- **Encargos**: pide una foto a otro personaje o recibe peticiones.
- **Acceso** por solicitud o con códigos de un solo uso.
- **Seis temas** inspirados en zonas de Azeroth.
- **Cinco idiomas:** español, inglés, francés, alemán y ruso.
- **Muro** con las fotos gratis y los creadores más populares. Solo sale quien lo activa.
- **Ocho filtros** que se pueden cambiar o quitar después de publicar.
- **Bloqueos y denuncias** desde cada foto o encargo.

El addon es gratuito y no gestiona pagos.

## Instalar

1. Descarga `OnlyFarms-….zip` de la última [versión](../../releases), o instálalo con WowUp pegando la dirección de este repositorio.
2. Extrae la carpeta `OnlyFarms` en `World of Warcraft\_forever_\Interface\AddOns`.
3. Reinicia el juego y escribe `/of`.

| Comando | Qué hace |
| --- | --- |
| `/of` | Abre o cierra el móvil |
| `/of Nombre` | Visita a otro personaje |
| `/of foto` | Abre la cámara |
| `/of minimapa` | Oculta o muestra el botón del minimapa |

## Publicar fotos (Windows, Mac y Linux)

Los addons no pueden leer archivos del disco. Para que tus capturas lleguen al carrete hace falta el **revelador**, un programa que se descarga aparte. Para ver las fotos de otros no lo necesitas.

1. Descarga el de tu sistema de la misma [versión](../../releases) y extráelo en una carpeta que vayas a conservar.
   - **Windows:** `OnlyFarms-Revelador-Windows.zip`. Haz doble clic en `OnlyFarms.bat`.
   - **Mac** (Intel y Apple Silicon): `OnlyFarms-Revelador-macOS.zip`. Haz doble clic en `OnlyFarms-Revelador`. La primera vez macOS lo bloquea, porque no está registrado en Apple; el `LEEME.txt` explica cómo abrirlo.
   - **Linux** (64 bits): `OnlyFarms-Revelador-Linux.zip`. Ejecuta `./OnlyFarms-Revelador` en un terminal.
2. Se crea un acceso «OnlyFarms». A partir de ahí, usa ese.
3. En el juego, haz la foto con la cámara del addon y pulsa **Revelar fotos**.

El revelador lee tu carpeta `Screenshots`, escribe en la carpeta del addon y no usa internet. No toca el juego ni automatiza nada. El código de Windows está en [`Revelador.ps1`](OnlyFarms-Revelador/Revelador.ps1) y el de Mac y Linux, en [`revelador/go`](revelador/go). GitHub compila los ejecutables a partir de ese código.

## Normas

- El carrete solo admite capturas hechas con la cámara del addon.
- Como máximo, la ropa interior del propio juego. Nada de contenido sexual.
- Rigen las normas de conducta de Blizzard.

## Moderación y privacidad

El administrador es el personaje **Jevymetalero Trencapomes**. Mientras tu perfil esté abierto puede ver tu cuenta y todas tus fotos, también las privadas y las exclusivas, y puede expulsar personajes. El addon lo explica y pide que lo aceptes antes de abrir el perfil. No ve tus encargos, salvo que alguien los denuncie. Con el perfil cerrado no recibe nada tuyo, y puedes seguir viendo fotos de otros.

## Límites

- Los dos jugadores necesitan el addon y estar conectados.
- Una foto tarda unos tres minutos en llegar la primera vez.
- Dentro de instancias no hay comunicación, y en combate los envíos se paran.

## Licencia

Todos los derechos reservados. Consulta [LICENSE](LICENSE).

Parodia no oficial, sin relación con Blizzard Entertainment ni con OnlyFans. World of Warcraft es una marca de Blizzard Entertainment.
