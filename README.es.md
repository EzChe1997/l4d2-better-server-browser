![Queue 4 Dead](docs/banner.png)

[English](README.md) · **Español**

# Queue 4 Dead

**El server browser potenciado para Left 4 Dead 2.** Encontrá una partida de versus con lugar para todo tu grupo, mirá quién ya está jugando y llevá a tus amigos con un clic.

Gratis, sin publicidad y sin crear ninguna cuenta.

> **Acceso anticipado:** Queue 4 Dead ya se puede usar, y la sigo mejorando todo el tiempo. Si encontrás un error o te falta algo, contámelo en [Issues](https://github.com/EzChe1997/queue-4-dead/issues). Si te gusta, [apoyar el proyecto](#apoyá-el-proyecto) me ayuda a dedicarle más tiempo.

> **Cómo se hizo:** Queue 4 Dead se hizo con IA (Claude, de Anthropic). La idea, cómo tiene que funcionar cada parte y las pruebas con mis amigos son míos, pero el código lo escribió la IA y no lo revisé línea por línea. El código es público, así que cualquiera puede revisarlo. Si encontrás algo mal, avisame en [Issues](https://github.com/EzChe1997/queue-4-dead/issues).

![Queue 4 Dead funcionando](docs/screenshot-es.png)

## Descarga

1. Bajá **`queue-4-dead.zip`** de la [última versión](https://github.com/EzChe1997/queue-4-dead/releases/latest).
2. Descomprimilo en cualquier carpeta (por ejemplo, Documentos).
3. Hacé doble clic en **`Queue 4 Dead.bat`**. La primera vez, también agrega Queue 4 Dead al menú Inicio.

**Necesitás:** Windows 10 u 11, Steam abierto y Left 4 Dead 2 instalado. Nada más.

Las actualizaciones se instalan solas al abrir la app. Cada una va firmada, así que la app solo instala versiones publicadas acá.

## Qué hace

### Encuentra partidas para tu grupo
- **Partidas en curso:** servers con una partida empezada y lugar para vos.
- **Salas:** salas que todavía no empezaron, como las del buscador del juego.
- Le decís cuántos son y solo te muestra partidas con esa cantidad de lugares libres.
- **Seguro / Probable / Depende** te dice qué tan seguro es que queden en el mismo equipo.
- Filtros por modo (versus, versus realista, supervivencia versus, búsqueda), ping máximo, tipo de server (vanilla, competitivo, ZoneMod), quién lo hostea (oficial de Valve, comunidad o un jugador) y campaña.
- Orden por mejor opción, menor ping o más lugares libres.
- Imagen del mapa, ping, lugares libres y etiquetas como **ESTUVISTE HACE 10 MIN** para los servers de los que recién saliste.

### Juega con tus amigos
- **Unirse a un amigo:** elegís un amigo y entrás a su grupo. Desde ahí, la app te lleva a donde vaya el líder, sea un server o una sala.
- Cuando el líder toca **Unirme**, entra todo el grupo al mismo tiempo.
- **¿El server está lleno?** La app lo sigue mirando y te mete apenas se libera un lugar.
- **Pausar** deja de seguir al líder un rato sin salir del grupo.

### Detalles que ayudan
- **Fijá** un server para que quede arriba y no se pierda cuando se actualiza la lista.
- **Favoritos** para los servers de la comunidad que te gustan.
- **Copiar link** para pasarle un server a amigos que no tienen la app.
- Se actualiza sola cuando volvés a la ventana o salís de una partida.
- En castellano e inglés.

## Privacidad

La app funciona con tu propio Steam. No hay cuentas ni servidores propios.

- **Las listas de servers y salas** vienen de Steam, igual que en el juego.
- **Tu grupo** viaja por tu estado de Steam ("rich presence"), que solo ven tus amigos de Steam. Se borra al cerrar la app.
- **Cuando el líder del grupo toca Unirme**, el destino también se manda por [ntfy.sh](https://ntfy.sh) en un canal secreto que solo conoce tu grupo, para que llegue un poco antes. Si ntfy.sh no anda, llega igual por Steam. Por el mismo canal se avisa cuando se libera un lugar en el server del líder.
- **Si activás "Aviso al instante de lugar libre"** (en la rueda), la app cierra Steam, agrega la opción de lanzamiento `-condebug` al juego y lo vuelve a abrir. Así el juego guarda su consola en `console.log`. La app solo busca ahí cuando alguien se va del server, y el archivo no sale de tu PC. Antes de tocar la configuración de Steam, guarda una copia (`localconfig.vdf.q4d-copia`). Se desactiva desde el mismo lugar.
- **Los avatares** vienen de los perfiles públicos de Steam, y **las actualizaciones**, de este repositorio.
- **Si tocás "Reportar un problema" y después Enviar**, se manda lo que escribiste y, si dejás marcada la casilla, el registro de la app. El registro incluye tu nombre de Steam, el de tus amigos del grupo y los servers a los que entraste. Llega a un canal privado al que solo accedo yo.

Nada más sale de tu PC. Sin estadísticas ni rastreo.

## Apoyá el proyecto

Queue 4 Dead es gratis y lo va a seguir siendo. Si te sirve, podés invitarme un café:

- [Cafecito](https://cafecito.app/ezche) (en pesos, desde Argentina)
- [Ko-fi](https://ko-fi.com/ezche) (en dólares, desde otros países)

## Colaborar

Si encontrás un error, lo más fácil es el botón **Reportar un problema** de la app: me llega con el registro y lo puedo revisar. Las ideas y los errores también se reciben en [Issues](https://github.com/EzChe1997/queue-4-dead/issues). Los pull requests también son bienvenidos: cada cambio se revisa antes de sumarlo.

Para cualquier otra cosa, podés escribirme a [ezche.contacto@gmail.com](mailto:ezche.contacto@gmail.com).

## Licencia

[PolyForm Noncommercial 1.0.0](LICENSE). Podés usarla, compartirla y modificarla gratis, pero no venderla ni usarla con fines comerciales.

---

Herramienta hecha por fans, sin relación con Valve. Left 4 Dead 2 es una marca de Valve Corporation.
