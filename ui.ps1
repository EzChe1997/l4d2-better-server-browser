# ui.ps1 - ventana del buscador (la carga finder.ps1; usa sus funciones y variables)

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
# Identidad propia en la barra de tareas (si no, se agrupa con PowerShell y muestra su ícono)
try {
    Add-Type -Name AppId -Namespace L4dShell -MemberDefinition '[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);'
    [void][L4dShell.AppId]::SetCurrentProcessExplicitAppUserModelID('L4D2.BuscadorDeVersus')
} catch {}
# Una sola app abierta por PC. Con dos abiertas, cada una avisaba algo distinto al grupo y se pisaban (el
# grupo "parpadeaba" cada 9 min y sonaba en todas las apps), y las dos le mandaban órdenes al juego.
# Si ya hay una abierta, se la trae adelante y esta se cierra. Al reiniciar por una actualización, la
# nueva espera a que la vieja termine de cerrarse.
if (-not $Screenshot -and -not $env:L4D2_TEST_NOGROUP) {
    $script:instanceMutex = New-Object Threading.Mutex($false, 'Local\L4D2.BuscadorDeVersus')
    $owned = $false
    $waitMs = if ($env:L4D2_RESTART) { 20000 } else { 0 }
    Remove-Item Env:\L4D2_RESTART -ErrorAction SilentlyContinue
    try { $owned = $script:instanceMutex.WaitOne($waitMs) } catch [Threading.AbandonedMutexException] { $owned = $true }
    if (-not $owned) {
        try {
            Add-Type -Name Front -Namespace L4dShell -MemberDefinition ('[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);' +
                '[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);' +
                '[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);')
            $other = Get-Process powershell -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $PID -and ($_.MainWindowTitle -like 'Queue 4 Dead*' -or $_.MainWindowTitle -like 'Buscador de versus*') } | Select-Object -First 1
            if ($other) {
                if ([L4dShell.Front]::IsIconic($other.MainWindowHandle)) { [void][L4dShell.Front]::ShowWindow($other.MainWindowHandle, 9) }
                [void][L4dShell.Front]::SetForegroundWindow($other.MainWindowHandle)
            }
        } catch {}
        [Environment]::Exit(0)
    }
}
if (-not ('L4dShell.Redraw' -as [type])) {
    Add-Type -Name Redraw -Namespace L4dShell -MemberDefinition ('[DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);' +
        '[DllImport("user32.dll")] public static extern bool RedrawWindow(IntPtr h, IntPtr rect, IntPtr rgn, uint flags);' +
        '[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);' +
        '[DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);')
}
. (Join-Path $here 'vpk.ps1')
[Windows.Forms.Application]::EnableVisualStyles()

$settings = Get-Settings

# ---------------- idioma ----------------
# Los textos de la app están escritos en español y pasan por L: si el idioma es inglés, L busca la frase
# en esta tabla (las que tienen {0}, {1}... se completan con -f). Lo que no está en la tabla sale en español.
# El idioma se elige en la rueda de ajustes; la primera vez se toma el de Windows (español o, si no, inglés).
$script:lang = [string]$settings.Language
if ($env:L4D2_LANG) { $script:lang = $env:L4D2_LANG }   # pruebas
if ($script:lang -notin 'es', 'en') { $script:lang = if ((Get-UICulture).TwoLetterISOLanguageName -eq 'es') { 'es' } else { 'en' } }
$script:EN = New-Object Collections.Hashtable([StringComparer]::Ordinal)
# español <TAB> inglés, una frase por línea (\n = salto de línea)
foreach ($line in (@'
   ·   en tu grupo	   ·   in your group
   ·   grupo de {0}	   ·   {0}'s group
  {0} ocultos (solo amigos / mutaciones).	  {0} hidden (friends only / mutations).
 Reiniciá cuando quieras.	 Restart whenever you like.
(Experimental) Primero los de poco ping y justo los lugares que necesitan (al entrar ustedes se llena la partida).\nLos 'seguros' siguen pesando.	(Experimental) Low ping and exactly the slots you need first (the game fills up when you join).\n'Safe' ones still weigh in.
1  (solo vos)	1  (just you)
Abrí L4D2 para ver también quién está jugando	Open L4D2 to also see who's playing
Actualizar la lista sola	Refresh the list automatically
Actualizarse sola al abrir	Update itself on launch
Agregar a favoritos	Add to favorites
Ajustes: actualizar sola, actualizaciones e idioma	Settings: auto refresh, updates and language
Al volver a esta ventana (si la lista tiene más de 2 min) y al salir de una partida o sala.	When you come back to this window (if the list is over 2 min old) and when you leave a game or lobby.
Alguien salió del grupo: ahora son {0}.	Someone left the group: there are {0} of you now.
Amigo	Friend
Buscando actualizaciones...	Checking for updates...
Buscando partidas en curso...	Searching for games in progress...
Buscando salas de espera...	Searching for lobbies...
Buscando...	Searching...
Buscar	Search
Buscar actualizaciones	Check for updates
Búsqueda	Scavenge
COMPETITIVO	COMPETITIVE
Cambiaste a {0}: busco de nuevo apenas termine esta búsqueda.	Switched to {0}: I'll search again as soon as this search ends.
Campañas	Campaigns
Competitivo	Competitive
Copiar link	Copy link
Dedicados	Dedicated
Dejar de seguir al líder un rato (seguís en el grupo).	Stop following the leader for a while (you stay in the group).
Del ping más bajo al más alto, sin mirar nada más.	From lowest to highest ping, nothing else.
Desmarcar	Unpin
Dónde está tu grupo	Where your group is
EN LA SALA	IN THE LOBBY
EN PARTIDA	IN GAME
ESTUVISTE HACE {0} H	YOU WERE HERE {0} H AGO
ESTUVISTE HACE {0} MIN	YOU WERE HERE {0} MIN AGO
ESTUVISTE RECIÉN	YOU WERE JUST HERE
ESTÁS ACÁ	YOU'RE HERE
El grupo tiene {0} jugadores: en versus entran hasta 4 por equipo.	Your group has {0} players: versus allows up to 4 per team.
El seguimiento está en pausa: tocá para que te vuelva a llevar con el líder.	Following is paused: click to go back to following the leader.
El server de {0} está lleno: te meto apenas se libere un lugar.	{0}'s server is full: I'll get you in as soon as a slot opens.
Elegí cuántos son y tocá Buscar.	Choose how many you are and click Search.
Elegí un amigo y entrás a su grupo: la app te lleva a su server o sala cada vez que se mueve.	Pick a friend to join their group: the app takes you to their server or lobby every time they move.
English (pronto)	English
Entrando a la sala...  Tus amigos del grupo te siguen solos.	Joining the lobby...  Friends in your group will follow you automatically.
Entrando a {0}...  Si quedan en equipos distintos: ESC > Cambiar de equipo.	Joining {0}...  If you end up on different teams: ESC > Change team.
Entrando al server...	Joining the server...
Español	Español
Estás acá	You're here
Estás en el grupo de {0}.	You're in {0}'s group.
Estás en el lobby de {0}.	You're in {0}'s lobby.
Estás en el server de {0}. Si se cambia de server o arma otro lobby, te llevo.	You're on {0}'s server. If they switch servers or start another lobby, I'll take you.
Estás en la última versión (v{0}).	You're on the latest version (v{0}).
FAVORITO	FAVORITE
Favoritos sin lugar ahora: {0}.  {1}	Favorites with no room right now: {0}.  {1}
Favoritos: no sirve en oficiales (cambian de puerto)	Favorites: not available for official servers (their port changes)
Filtros	Filters
Filtros ({0})	Filters ({0})
GRANDE ({0})	LARGE ({0})
GRUPO ARMADO ({0})	PREMADE ({0})
HOST LOCAL	LOCAL HOST
Herramienta de fans, sin relación con Valve	Fan-made tool, not affiliated with Valve
♥  Apoyar	♥  Support
La app es y va a seguir siendo gratis. Si te sirve, podés invitarme un café.	The app is free and will stay free. If it helps you, you can buy me a coffee.
Es gratis y lo va a seguir siendo. Si te sirve, invitame un café:	It's free and will stay free. If it helps you, buy me a coffee:
Host local	Local host
Ideales primero	Best match first
Idioma	Language
Incluir mutaciones	Include mutations
Incluir servers de más de 8	Include servers with more than 8
Incluir solo amigos	Include friends-only
Instala las versiones nuevas de la app apenas la abrís.	Installs new versions of the app as soon as you open it.
JUSTO PARA USTEDES	JUST RIGHT FOR YOU
Jugás solo por ahora.	You're playing solo for now.
Abrí L4D2 para ver a tu grupo.	Open L4D2 to see your group.
La partida de {0} se llenó mientras entrabas: te meto apenas se libere un lugar.	{0}'s game filled up while you were joining: I'll get you in as soon as a slot opens.
La partida del lobby de {0} arrancó: entrás con el lobby.	The game from {0}'s lobby started: you're going in with the lobby.
Las partidas en curso de la lista de Steam son todas de servers dedicados. Las que hostea un jugador aparecen en "Salas de espera".	Games in progress from Steam's list are all on dedicated servers. Player-hosted ones show up in "Lobbies".
Las salas de espera son partidas comunes del juego: no hay ZoneMod ni competitivos. Para eso mirá "Partidas en curso".	Lobbies are regular matchmaking games: no ZoneMod or competitive configs. For those, check "Games in progress".
Link copiado. Pegáselo a tus amigos (Discord/WhatsApp).	Link copied. Send it to your friends (Discord, WhatsApp...).
Lleno	Full
Líder	Leader
Líder del grupo: los demás lo siguen a su server o sala	Group leader: everyone else follows them to their server or lobby
MAPA CUSTOM	CUSTOM MAP
MARCADO	PINNED
MUTACIÓN	MUTATION
Mapas custom / otros	Custom maps / other
Marcar	Pin
Menor ping	Lowest ping
Modo	Mode
Ordenar	Sort
Modo de juego a buscar: versus, versus realista, versus supervivencia o búsqueda (scavenge)	Game mode to search: versus, realism versus, survival versus or scavenge
Mostrando {0} de {1} servers {2} con gente ({3} seguros).	Showing {0} of {1} {2} servers with players ({3} safe).
Mostrando {0} de {1} {2} ({3} seguros).{4}  Última búsqueda: {5}	Showing {0} of {1} {2} ({3} safe).{4}  Last search: {5}
Mostrando {0} partidas {1} ({2} seguras): son oficiales de Valve con sala pública de ese modo.  {3}	Showing {0} {1} games ({2} safe): official Valve servers with a public lobby for that mode.  {3}
Mutaciones	Mutations
Más lugares	Most slots
Más lugares libres	Most free slots
Más opciones: servers grandes, solo amigos y mutaciones	More options: large servers, friends only and mutations
Más seguros	Safest
Más seguros primero	Safest first
Nada coincide con estos filtros ahora. Probá con otra campaña, modo o tipo de server.	Nothing matches these filters right now. Try another campaign, mode or server type.
Nada con estos filtros. Casi todos los servers ZoneMod y de mapas custom están en EE.UU. (150-190 ms): subí el ping máximo a 200 y tocá Buscar.	Nothing matches these filters. Almost all ZoneMod and custom map servers are in the US (150-190 ms): raise max ping to 200 and click Search.
Ningún amigo con L4D2 o la app abierta ahora	No friends with L4D2 or the app open right now
No encuentro Left 4 Dead 2 instalado.	Can't find Left 4 Dead 2 installed.
No encuentro tu cuenta de Steam: abrí Steam.	Can't find your Steam account: make sure Steam is open.
No hay salas de espera de versus con lugar para ustedes ahora. Probá de nuevo en un rato.	No versus lobbies with room for you right now. Try again in a bit.
No hay servers con lugar. Probá subir el ping máximo o buscar de nuevo en un rato.	No servers with room. Try raising max ping or search again in a bit.
No pude abrir la prueba: {0}	Couldn't open the test: {0}
No pude buscar actualizaciones: {0}	Couldn't check for updates: {0}
No pude meterte en el server de {0} después de 4 intentos. Entrá a mano o esperá a que se mueva.	Couldn't get you into {0}'s server after 4 tries. Join manually or wait for them to move.
OFICIAL VALVE	VALVE OFFICIAL
Oficiales de Valve	Valve official
Oficiales sin sala pública	Official, no public lobby
Otra región	Other region
Otro (20 a 400 ms), y Enter:	Custom (20–400 ms), press Enter:
PRIVADA	PRIVATE
Para jugar con un amigo: 'Unirse a un amigo'.	To play with a friend: 'Join a friend'.
Para seguir a {0}, abrí L4D2: la app mira en tu Steam dónde está mientras jugás.	To follow {0}, open L4D2: the app uses Steam to see where they are while you play.
Partidas	Games
Partidas 5v5 o más grandes	5v5 or bigger games
Partidas de 5 contra 5 o más grandes. Cambiarlo vuelve a buscar.	5 vs 5 or bigger games. Changing it searches again.
Partidas en curso	Games in progress
Partidas en servers oficiales sin sala pública: casi siempre son de 'solo amigos' o privadas.\nSi entrás directo, el juego te mete igual en una partida de solo amigos.	Games on official servers with no public lobby: almost always 'friends only' or private.\nIf you join directly, the game still puts you in a friends-only match.
Pausar	Pause
Pidiendo la lista de servidores a Steam...	Asking Steam for the server list...
Pidiéndole a Steam las salas de espera de {0}...	Asking Steam for {0} lobbies...
Ping máx.	Max ping
Ping máximo	Max ping
Primero donde seguro quedan en el mismo equipo, después por ping.	Servers where you're sure to land on the same team first, then by ping.
Primero los ideales	Best match first
Primero los que tienen más lugares libres (después, por ping).	Most free slots first (then by ping).
PÚBLICA	PUBLIC
Queda 1	1 left
Quedan {0}	{0} left
Queue 4 Dead  ·  por EzChe	Queue 4 Dead  ·  by EzChe
Queue 4 Dead: el server browser potenciado para Left 4 Dead 2	Queue 4 Dead: the supercharged server browser for Left 4 Dead 2
Quitar de favoritos	Remove from favorites
Quién hostea: oficiales de Valve, servers dedicados de la comunidad o un jugador	Who hosts: Valve, community dedicated servers or a player
Qué se juega en el server: vanilla, competitivo (confogl) o ZoneMod	What's played on the server: vanilla, competitive (confogl) or ZoneMod
Realismo, Taaannnkk! y otros	Realism, Taaannnkk! and others
Reanudar	Resume
Reiniciar	Restart
Reiniciar para usar la v{0}	Restart to use v{0}
Revisando si esta partida oficial es pública (no de solo amigos). Tarda unos segundos. Tocá la tarjeta para marcarla y no perderla de vista.	Checking whether this official game is public (not friends only). Takes a few seconds. Click the card to pin it so you don't lose it.
SALA DE ESPERA	LOBBY
SIN PARTIDA (ESPERAN GENTE)	NOT STARTED (WAITING FOR PLAYERS)
SOLO AMIGOS	FRIENDS ONLY
SOLO AMIGOS?	FRIENDS ONLY?
Sala de espera	Lobby
Salas	Lobbies
Salas de espera	Lobbies
Salas que todavía no arrancaron, como las del buscador del juego	Lobbies that haven't started yet, like the ones in the game's matchmaking
Salir	Leave
Saliste del grupo.	You left the group.
Se instaló la versión {0}	Version {0} was installed
Se liberó un lugar en el server de {0}: entrando...	A slot opened on {0}'s server: joining...
Se sumó alguien al grupo: ahora son {0}.	Someone joined the group: there are {0} of you now.
Seguimiento activado: te llevo con {0}.	Following again: I'll take you to {0}.
Seguimiento en pausa.	Following paused.
Seguimiento en pausa. 'Reanudar' lo vuelve a activar.	Following paused. 'Resume' turns it back on.
Servers con una partida ya empezada y lugar libre	Servers with a game already underway and a free slot
Servers de más de 8	Servers with more than 8
Servers solo de amigos	Friends-only servers
Servers versus con mutaciones u otro modo (realismo, Taaannnkk!, etc.).	Versus servers with mutations or another mode (realism, Taaannnkk!, etc.).
Sin límite	No limit
Sos el líder: te siguen a donde vayas.	You're the leader: they follow you wherever you go.
Te llevo a donde vaya {0}.	I'll take you wherever {0} goes.
Te uniste al grupo de {0}. Te llevo a donde vaya.	You joined {0}'s group. I'll take you wherever they go.
Tipo	Type
Todas	All
Todas las campañas	All campaigns
Todos	All
Tu grupo	Your group
Tu región	Your region
Unirme	Join
Unirse a un amigo  ▾	Join a friend  ▾
Verificando...	Checking...
Versión {0}	Version {0}
Versus realista	Realism versus
Versus supervivencia	Survival versus
Vos	You
Ya estás en el server de {0}.	You're already on {0}'s server.
Ya se instaló la versión {0}: reiniciá la app para usarla.	Version {0} is already installed: restart the app to use it.
Ya te llevé al server de {0} ({1}). Te llevo de nuevo cuando se mueva.	I already took you to {0}'s server ({1}). I'll take you again when they move.
a más de {0} ms	over {0} ms
con la app abierta	with the app open
de más de 8	with more than 8
en el menú de L4D2	in the L4D2 menu
en una sala de espera	in a lobby
jugando en un server	playing on a server
salas de espera	lobbies
sin lugar para ustedes	without room for you
{0}   (pegalo en Win+R con el juego abierto)	{0}   (paste it in Win+R with the game open)
{0}   (pegalo en Win+R)   o en la consola del juego: connect {1}	{0}   (paste it in Win+R)   or in the game console: connect {1}
{0}  ·  Capítulo {1}	{0}  ·  Chapter {1}
{0} de solo amigos	{0} friends-only
{0} eligió una partida: te llevo ya.	{0} picked a game: taking you there now.
{0} está en el menú del juego. Cuando entre a un server o arme un lobby, te llevo.	{0} is in the game menu. When they join a server or start a lobby, I'll take you.
{0} está en otro server: te llevo.	{0} is on another server: taking you there.
{0} está en un lobby. Te llevo...	{0} is in a lobby. Taking you there...
{0} está en un server: te llevo.	{0} is on a server: taking you there.
{0} ms	{0} ms
{0} campañas	{0} campaigns
{0} mutaciones	{0} mutations
{0} no está jugando L4D2 ahora.	{0} isn't playing L4D2 right now.
{0} por campaña / modo / server	{0} by campaign / mode / server
{0} ya está en tu grupo.	{0} is already in your group.
{0}: en el menú del juego	{0}: in the game menu
{0}: no está jugando L4D2	{0}: not playing L4D2
Marcado. Clic para desmarcarlo.	Pinned. Click to unpin.
Clic para marcarlo: queda arriba de la lista y no se pierde cuando se actualiza.	Click to pin it: it stays at the top of the list and isn't lost when the list refreshes.
Clic derecho: favoritos.	Right click: favorites.
No hay salas de espera de {0} con lugar para ustedes ahora. Se juega mucho menos que el versus: mirá también en Partidas en curso o probá en un rato.	No {0} lobbies with room for you right now. It's played much less than versus: also check Games in progress or try again in a bit.
No hay partidas de {0} con lugar para ustedes ahora. Se juega mucho menos que el versus: mirá también en Salas de espera o probá en un rato.	No {0} games with room for you right now. It's played much less than versus: also check Lobbies or try again in a bit.
1 marcado ya no aparece (se llenó o se vació).	1 pinned server no longer shows up (it filled up or emptied).
{0} marcados ya no aparecen (se llenaron o se vaciaron).	{0} pinned servers no longer show up (they filled up or emptied).
  Afuera: {0}.	  Filtered out: {0}.
  Ocultos: {0}.	  Hidden: {0}.
de {0}	{0}
Seguro	Safe
Probable	Likely
Depende	Depends
Ups, algo falló (quedó anotado en eventos.log): {0}	Oops, something went wrong (logged to eventos.log): {0}
Herramienta de fans, sin relación con Valve	Fan-made tool, not affiliated with Valve
Reportar un problema	Report a problem
¿Encontraste un error o te falta algo? Contámelo y me llega directo.	Found a bug or missing something? Tell me here and it goes straight to me.
Contame qué pasó y qué esperabas que pasara. Cuanto más detalle, mejor.	Tell me what happened and what you expected to happen. The more detail, the better.
Adjuntar el registro de la app (recomendado)	Attach the app's log (recommended)
El registro dice qué vio y qué hizo la app: incluye tu nombre de Steam, el de tus amigos del grupo y los servers a los que entraste.	The log shows what the app saw and did: it includes your Steam name, your group friends' names and the servers you joined.
Ver qué se envía	See what gets sent
Enviar	Send
Cancelar	Cancel
Mandando el reporte...	Sending your report...
¡Gracias! Tu reporte llegó.	Thanks! Your report was sent.
No pude mandar el reporte ahora: lo mando solo la próxima vez que abras la app.	Couldn't send the report right now: I'll send it automatically next time you open the app.
Ya estoy mandando un reporte.	Already sending a report.
Aviso al instante de lugar libre	Instant free-slot alert
Tu grupo se entera en el momento cuando alguien se va del server en el que estás.	Your group finds out right away when someone leaves the server you're on.
No encontré la configuración de Steam en esta PC.	Couldn't find Steam's settings on this PC.
Reiniciando Steam para cambiar la opción del juego...	Restarting Steam to change the launch option...
No pude cambiar la opción del juego. Probá de nuevo con Steam abierto y el juego cerrado.	Couldn't change the launch option. Try again with Steam open and the game closed.
Listo: desde la próxima vez que abras el juego, tu grupo se entera al instante cuando se libera un lugar.	Done: next time you launch the game, your group will know the moment a slot opens.
Listo: saqué la opción del juego.	Done: I removed the launch option.
Cerrá el juego y tocá esto de nuevo: para cambiar la opción hay que reiniciar Steam.	Close the game and click this again: changing the launch option needs a Steam restart.
Cuando alguien se va del server, el server tarda hasta 25 s en mostrar el lugar libre. Con esto, tu juego lo ve en el momento y la app le avisa a tu grupo para que entre ya. Alcanza con que lo active el líder.	When someone leaves a server, the server takes up to 25 s to show the free slot. With this, your game sees it instantly and the app tells your group so they can jump in. Only the leader needs it.
Para activarlo, la app cierra Steam, agrega la opción -condebug al juego (tus otras opciones quedan igual) y lo vuelve a abrir.	To turn it on, the app closes Steam, adds the -condebug option to the game (your other options stay the same) and opens Steam again.
La app cierra Steam, saca la opción -condebug del juego y lo vuelve a abrir.	The app closes Steam, removes the -condebug option from the game and opens Steam again.
Activar	Turn on
Desactivar	Turn off
'@ -split "`r?`n")) {
    $kv = $line -split "`t"
    if ($kv.Count -eq 2) { $script:EN[$kv[0].Replace('\n', "`n")] = $kv[1].Replace('\n', "`n") }
}
function L([string]$es) {
    if ($script:lang -eq 'es') { return $es }
    $t = $script:EN[$es]
    if ($t) { return $t }
    return $es
}
# Textos que arma el buscador (finder.ps1, a veces en otro hilo): se traducen al mostrarlos
$script:EN_RX = @(
    @('^Midiendo ping de servers versus con lugar\.\.\. \((\d+) contestaron de (\d+)\)$', 'Pinging versus servers with room... ($1 of $2 replied)'),
    @('^Midiendo ping de (\d+) servers versus con lugar\.\.\.$', 'Pinging $1 versus servers with room...'),
    @('^Reintentando (\d+) servers que no contestaron\.\.\.$', 'Retrying $1 servers that didn''t reply...'),
    @('^Revisando si siguen teniendo lugar\.\.\.$', 'Checking they still have room...'),
    @('^Revisando cuáles partidas oficiales son públicas\.\.\.$', 'Checking which official games are public...'),
    @('^Pidiendo la lista de servidores a Steam\.\.\.$', 'Asking Steam for the server list...'),
    @('^Steam está ocupado con la lista de servidores, reintentando\.\.\.$', 'Steam is busy with the server list, retrying...'),
    @('^Steam tardó demasiado en dar la lista de servidores\.$', 'Steam took too long to send the server list.'),
    @('^No pude pedirle la lista de servidores a Steam: ', 'Couldn''t get the server list from Steam: '),
    @('^Listo: (\d+) servers \((\d+) seguros\)\. ', 'Done: $1 servers ($2 safe). '),
    @('^No encuentro Left 4 Dead 2 instalado\.$', 'Can''t find Left 4 Dead 2 installed.'),
    @('^No encuentro ', 'Can''t find '),
    @('^Steam tardó demasiado en responder\.$', 'Steam took too long to respond.'),
    @('^Steam no terminó de responder \(la salida quedó abierta\)\.$', 'Steam didn''t finish responding.'),
    @('^No pude leer las salas de Steam\. ', 'Couldn''t read Steam lobbies. '),
    @('^Quedan (\d+) lugares de 8\.$', '$1 of 8 slots left.'),
    @('^Entran los (\d+) en el mismo equipo \(quedan (\d+) lugares de 8\)\.$', 'All $1 fit on the same team ($2 of 8 slots left).'),
    @('^Quedan (\d+) lugares, pero los pueden separar: cambiense de equipo en la sala antes de empezar\.$', '$1 slots left, but you might get split up: switch teams in the lobby before starting.'),
    @('^Hay lugar para (\d+) juntos sea cual sea el reparto$', 'Room for $1 together however teams are split'),
    @('^Seguramente (\d+) vs (\d+) ', 'Probably $1 vs $2 '),
    @('^Depende de como esten repartidos ', 'Depends on how teams are split '),
    @('entraron juntos: ', 'joined together: '),
    @('^Sala de espera  ·  ', 'Lobby  ·  '),
    @('Server oficial de Valve$', 'Official Valve server'),
    @('Server dedicado$', 'Dedicated server'),
    @('La hostea un jugador$', 'Hosted by a player'),
    @('Sala pública$', 'Public lobby'),
    @('  ·  Capítulo (\d+)', '  ·  Chapter $1'),
    @('  ·  Búsqueda$', '  ·  Scavenge')
)
function Convert-FinderText([string]$s) {
    if ($script:lang -eq 'es' -or -not $s) { return $s }
    $t = $script:EN[$s]
    if ($t) { return $t }
    foreach ($r in $script:EN_RX) { $s = $s -replace $r[0], $r[1] }
    return $s
}
$mapDir = Join-Path $here 'mapas'
New-Item -ItemType Directory -Force $mapDir | Out-Null
# Mapas custom: lo aprendido (campaña/mapa -> Workshop) se guarda en mapas\custom.json
$customFile = Join-Path $mapDir 'custom.json'
$script:customIx = Get-CustomIndex $customFile
$script:wsPending = @{}   # portadas que faltan bajar
$script:wsTried = @{}     # ya intentadas en esta sesion (para no reintentar en bucle)

# Registro de eventos (eventos.log, al lado de la app): que vio, que decidio y que ordenes le mando al juego.
# Sirve para entender bugs que pasan jugando (p. ej. "me saco del server"). Se recorta solo al pasar 1 MB.
$logFile = Join-Path $here 'eventos.log'
function Write-AppLog([string]$msg) {
    if ($Screenshot) { return }
    try {
        if ((Test-Path $logFile) -and (Get-Item $logFile).Length -gt 1MB) { Move-Item $logFile (Join-Path $here 'eventos.anterior.log') -Force }
        [IO.File]::AppendAllText($logFile, "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff')  $msg`r`n", (New-Object Text.UTF8Encoding($false)))
    } catch {}
}
Write-AppLog "=== App abierta (v$AppVersion). Seguir=$([bool]$settings.SteamFollow) a $($settings.FollowSteamId); compartir=$([bool]$settings.Share)"

# ---------------- trabajo en segundo plano ----------------
# Todo lo que espera a internet o lee archivos grandes corre en otro hilo, asi la ventana
# nunca queda "No responde". Cuando termina, el resultado se procesa en la ventana.
$iss = [Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
foreach ($fn in 'Get-SidHash', 'Get-SteamStatus',
    'Get-LocalFriends', 'Get-ApiKey', 'Find-L4D2Path', 'Read-VpkIndex', 'Read-VpkFile', 'Export-MapImages', 'Export-Spinner', 'Export-UiArt', 'Get-LobbyJson',
    'Get-SteamAvatars', 'Get-WorkshopImages', 'Get-InstalledAddonMaps',
    'Install-Update', 'Get-MySteamId', 'Start-LobbyHelper', 'Receive-LobbyHelper') {
    $iss.Commands.Add((New-Object Management.Automation.Runspaces.SessionStateFunctionEntry($fn, (Get-Item "function:$fn").Definition)))
}
foreach ($v in 'keyFile') {
    $iss.Variables.Add((New-Object Management.Automation.Runspaces.SessionStateVariableEntry($v, (Get-Variable $v -ValueOnly), '')))
}
$pool = [RunspaceFactory]::CreateRunspacePool(1, 4, $iss, $Host)
$pool.Open()
$script:jobs = New-Object System.Collections.ArrayList
$script:busy = @{}

# Lectores de "una línea por evento" (la salida del vigía de Steam, la conexión abierta con ntfy.sh): leen
# en otro hilo y entregan cada línea a la ventana apenas llega, así la app reacciona a eventos en vez de
# preguntar cada tanto.
if (-not ('L4dLines' -as [type])) {
    Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @"
using System;
using System.IO;
using System.Net;
using System.Threading;
using System.Windows.Forms;
public class L4dLines {
    volatile bool stop;
    WebResponse resp;
    public static L4dLines FromReader(TextReader r, Control ui, Action<string> onLine, Action<string> onEnd) {
        var x = new L4dLines();
        var t = new Thread(() => x.Loop(r, ui, onLine, onEnd));
        t.IsBackground = true; t.Start();
        return x;
    }
    // idleMs: si no llega nada (ni el "sigo acá" de ntfy, cada 45 s) en ese tiempo, la conexión se da por muerta
    public static L4dLines FromUrl(string url, int idleMs, Control ui, Action<string> onLine, Action<string> onEnd) {
        var x = new L4dLines();
        var t = new Thread(() => {
            TextReader r;
            try {
                var req = (HttpWebRequest)WebRequest.Create(url);
                req.Timeout = 15000; req.ReadWriteTimeout = idleMs; req.UserAgent = "l4d2-finder";
                x.resp = req.GetResponse();
                r = new StreamReader(x.resp.GetResponseStream());
            } catch (Exception e) { if (!x.stop) Post(ui, onEnd, e.Message); return; }
            x.Loop(r, ui, onLine, onEnd);
        });
        t.IsBackground = true; t.Start();
        return x;
    }
    void Loop(TextReader r, Control ui, Action<string> onLine, Action<string> onEnd) {
        string err = "";
        try { string l; while (!stop && (l = r.ReadLine()) != null) { if (!Post(ui, onLine, l)) return; } }
        catch (Exception e) { err = e.Message; }
        if (!stop) Post(ui, onEnd, err);
    }
    static bool Post(Control ui, Action<string> a, string s) {
        try { if (ui.IsDisposed) return false; ui.BeginInvoke(a, s); return true; } catch { return false; }
    }
    public void Stop() { stop = true; try { if (resp != null) resp.Close(); } catch { } }
}
"@
}
[Net.ServicePointManager]::DefaultConnectionLimit = 16
# Tarjeta que, una vez armada, se pinta copiando su imagen directo a la pantalla (BitBlt): es lo más rápido
# que hay en Windows, y así al scrollear rápido (incluso maximizada) no quedan rayas.
if (-not ('L4dCard' -as [type])) {
    Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;
public class L4dCard : Panel {
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr hdc);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr hdc);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr hdc, IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool BitBlt(IntPtr dst, int x, int y, int w, int h, IntPtr src, int sx, int sy, int rop);
    IntPtr face = IntPtr.Zero;
    public L4dCard() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true); }
    public void SetFace(Bitmap b) {
        Free();
        face = b.GetHbitmap(Color.Black);
        SetStyle(ControlStyles.Opaque, true);
        Invalidate();
    }
    protected override void OnPaintBackground(PaintEventArgs e) { if (face == IntPtr.Zero) base.OnPaintBackground(e); }
    protected override void OnPaint(PaintEventArgs e) {
        if (face == IntPtr.Zero) { base.OnPaint(e); return; }
        Rectangle r = e.ClipRectangle;
        IntPtr hdc = e.Graphics.GetHdc();
        try {
            IntPtr mem = CreateCompatibleDC(hdc);
            IntPtr old = SelectObject(mem, face);
            BitBlt(hdc, r.X, r.Y, r.Width, r.Height, mem, r.X, r.Y, 0x00CC0020);
            SelectObject(mem, old);
            DeleteDC(mem);
        } finally { e.Graphics.ReleaseHdc(hdc); }
    }
    void Free() { if (face != IntPtr.Zero) { DeleteObject(face); face = IntPtr.Zero; } }
    protected override void Dispose(bool disposing) { Free(); base.Dispose(disposing); }
}
"@
}   # la conexión abierta con ntfy no debe trabar los avisos que mandamos

# Corre $work en segundo plano (uno a la vez por nombre) y despues llama $done con (resultado, error)
function Start-Async([string]$name, [scriptblock]$work, [object[]]$argv, [scriptblock]$done) {
    if ($script:busy[$name]) { return }
    $ps = [PowerShell]::Create(); $ps.RunspacePool = $pool
    [void]$ps.AddScript($work.ToString())
    foreach ($a in $argv) { [void]$ps.AddArgument($a) }
    $script:busy[$name] = $true
    [void]$script:jobs.Add(@{ Name = $name; PS = $ps; H = $ps.BeginInvoke(); Done = $done; Started = Get-Date })
    $pumpTimer.Start()   # solo corre mientras haya algo en segundo plano
}

function Get-First($res) {
    if ($null -eq $res -or $res.Count -eq 0) { return $null }
    $x = $res[0]
    if ($x -is [Management.Automation.PSObject] -and $x.BaseObject -is [hashtable]) { $x = $x.BaseObject }
    return $x
}

$pumpTimer = New-Object Windows.Forms.Timer
$pumpTimer.Interval = 150
$script:searchState = $null
$pumpTimer.add_Tick({
        if ($script:busy['servers'] -and $script:searchState -and $status.Text -ne (Convert-FinderText $script:searchState.Msg)) { $status.Text = Convert-FinderText $script:searchState.Msg }
        if ($script:busy['servers']) { try { Add-LiveRows } catch { Write-AppLog "Error mostrando servers a medida que llegan: $($_.Exception.Message)" } }
        if ($script:busy['servers'] -and $script:searchState -and $script:searchState.Msg -ne $script:searchLogged) {
            $script:searchLogged = $script:searchState.Msg
            Write-AppLog "Búsqueda: $($script:searchLogged)"
        }
        for ($i = $script:jobs.Count - 1; $i -ge 0; $i--) {
            $j = $script:jobs[$i]
            if (-not $j.H.IsCompleted) {
                # Una búsqueda que no termina en 2 min se da por trabada: se corta y se avisa en qué paso quedó
                # (antes la ruedita quedaba girando para siempre)
                if ($j.Name -in 'servers', 'lobbies' -and ((Get-Date) - $j.Started).TotalSeconds -gt 120) {
                    $script:jobs.RemoveAt($i); $script:busy[$j.Name] = $false
                    $step = if ($j.Name -eq 'servers' -and $script:searchState) { $script:searchState.Msg } else { '' }
                    Write-AppLog "Búsqueda [$($j.Name)] trabada más de 2 min (paso: '$step'): la corto."
                    try { [void]$j.PS.BeginStop($null, $null) } catch {}
                    try { & $j.Done $null "La búsqueda se trabó ($step). Probá de nuevo; si sigue pasando, mandame eventos.log." } catch {}
                }
                continue
            }
            $script:jobs.RemoveAt($i)
            $script:busy[$j.Name] = $false
            $res = $null; $err = $null
            try {
                $res = $j.PS.EndInvoke($j.H)
                if ($j.PS.Streams.Error.Count) { $err = $j.PS.Streams.Error[0].Exception.Message }
            } catch {
                $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }
                $err = $e.Message
            } finally { $j.PS.Dispose() }
            if ($err) { Write-AppLog "Error en segundo plano [$($j.Name)]: $err" }
            if ($j.Name -in 'servers', 'lobbies') { Write-AppLog ("Búsqueda [{0}] terminó en {1:N0} s: {2}" -f $j.Name, ((Get-Date) - $j.Started).TotalSeconds, $(if ($err) { 'con error' } elseif ($j.Name -eq 'servers') { "$(@($res).Count) servers" } else { 'ok' })) }
            try { & $j.Done $res $err } catch { Write-AppLog "Error [$($j.Name)]: $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"; if ($Screenshot) { [IO.File]::AppendAllText("$Screenshot.error.txt", "[$($j.Name)] $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber): $($_.InvocationInfo.Line.Trim())`r`n") } }
        }
        if ($script:jobs.Count -eq 0) { $this.Stop() }
    })

# La busqueda de servers corre en la ventana, pero atiende a Windows mientras espera respuestas
$Pump = { [Windows.Forms.Application]::DoEvents() }

# ---------------- estilo ----------------
function RGB($r, $g, $b) { [Drawing.Color]::FromArgb($r, $g, $b) }
# Colores al estilo del menu de L4D2: negros calidos, texto hueso y rojo sangre
$C = @{
    Bg = RGB 17 16 15; Panel = RGB 28 27 25; Card = RGB 34 33 31; CardHi = RGB 54 52 49
    Text = RGB 234 229 219; Dim = RGB 152 147 138; Input = RGB 12 12 11
    Accent = RGB 158 22 22; AccentHi = RGB 198 34 30
    Green = RGB 104 190 92; Amber = RGB 228 168 60; Gray = RGB 112 108 102; Orange = RGB 230 106 52
    Blue = RGB 122 160 214
}

# Fuentes del juego: Trade Gothic (la de los menus) y Stubble (la de los titulos). Salen de
# left4dead2\resource\*.vfont la primera vez (mapas\fuentes). Si no estan, se usa Segoe UI.
$fontDir = Join-Path $mapDir 'fuentes'
if (-not (Test-Path (Join-Path $fontDir 'tgb.ttf'))) { try { $gp = Find-L4D2Path; if ($gp) { [void](Export-GameFonts $gp $fontDir) } } catch {} }
if (-not ('L4dFontReg' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class L4dFontReg {
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResourceEx(string file, uint fl, IntPtr res);
}
"@
}
# GDI+ (PrivateFontCollection) arma la fuente y GDI (AddFontResourceEx privado) la dibuja en los controles
$gameFonts = New-Object Drawing.Text.PrivateFontCollection
foreach ($n in 'tgb', 'tg', 'stubble-bold') {
    $p = Join-Path $fontDir "$n.ttf"
    if (Test-Path $p) { try { $gameFonts.AddFontFile($p); [void][L4dFontReg]::AddFontResourceEx($p, 0x10, [IntPtr]::Zero) } catch {} }
}
$fontFam = @{}
foreach ($ff in $gameFonts.Families) { $fontFam[$ff.Name] = $ff }
function New-GameFont([string]$name, [single]$size, [string]$fallback, [single]$fallbackSize) {
    if ($fontFam[$name]) { return New-Object Drawing.Font($fontFam[$name], $size, [Drawing.FontStyle]::Regular) }
    return New-Object Drawing.Font($fallback, $fallbackSize)
}
$F = @{
    Title = New-GameFont 'Stubble bold' 19 'Segoe UI Semibold' 16
    Sub   = New-GameFont 'TradeGothic' 10 'Segoe UI' 9
    H     = New-GameFont 'Trade Gothic Bold' 15 'Segoe UI Semibold' 12.5
    Body  = New-GameFont 'TradeGothic' 10.5 'Segoe UI' 9.5
    Small = New-GameFont 'TradeGothic' 10 'Segoe UI' 8.75
    Chip  = New-GameFont 'Trade Gothic Bold' 9 'Segoe UI Semibold' 8.25
    Ping  = New-GameFont 'Trade Gothic Bold' 16 'Segoe UI Semibold' 13
    Btn   = New-GameFont 'Trade Gothic Bold' 12 'Segoe UI Semibold' 10
    Slots = New-GameFont 'Trade Gothic Bold' 27 'Segoe UI Semibold' 21
    SlotsSub = New-GameFont 'Trade Gothic Bold' 10 'Segoe UI Semibold' 8.5
}
$script:gameLook = [bool]$fontFam['Trade Gothic Bold']   # con las fuentes del juego, titulos y botones en mayusculas
function Get-UiText([string]$s) { if ($script:gameLook) { return $s.ToUpper() } return $s }

# ($campaigns y Get-CampaignKey vienen de finder.ps1)

function Get-MapTitle([string]$map) {
    if ($map -match '^(c\d+)m(\d+)_' -and $campaigns.Contains($Matches[1])) {
        return ((L "{0}  ·  Capítulo {1}") -f $($campaigns[$Matches[1]]), $($Matches[2]))
    }
    return $map
}

$script:imgCache = @{}
function Get-MapImage([string]$map) {
    $cands = @($map.ToLower())
    if ($map -match '^(c\d+)m') { $cands += $Matches[1].ToLower() }
    foreach ($k in $campaigns.Keys) { if ($map -like "*$($campaigns[$k])*") { $cands += $k } }   # servers que informan el nombre lindo
    foreach ($n in $cands) {
        if ($n -notmatch '^[a-z0-9_]+$') { continue }   # nombres raros (con : o []) no son archivos
        if ($script:imgCache.ContainsKey($n)) { return $script:imgCache[$n] }
        $imgFile = [IO.Path]::Combine($mapDir, "$n.png")
        if (-not [IO.File]::Exists($imgFile)) { $imgFile = [IO.Path]::Combine($mapDir, "$n.jpg") }   # portadas de la Workshop
        if ([IO.File]::Exists($imgFile)) {
            try {
                $img = [Drawing.Image]::FromStream((New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($imgFile))))
                $script:imgCache[$n] = $img
                return $img
            } catch { return $null }   # puede estar a medio escribir mientras se extraen las imagenes
        }
    }
    return $null
}

function New-Text([string]$text, $font, $color) {
    $l = New-Object Windows.Forms.Label
    $l.Text = $text; $l.Font = $font; $l.ForeColor = $color; $l.BackColor = [Drawing.Color]::Transparent
    $l.AutoSize = $true
    return $l
}

function New-FlatButton([string]$text, $bg, $hover, [int]$w, [int]$h) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $text; $b.Font = $F.Btn; $b.ForeColor = $C.Text; $b.BackColor = $bg
    $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0
    $b.FlatAppearance.MouseOverBackColor = $hover; $b.FlatAppearance.MouseDownBackColor = $hover
    $b.Size = New-Object Drawing.Size($w, $h); $b.Cursor = 'Hand'
    return $b
}

function New-Chip([string]$text, $bg, $fg) {
    $l = New-Text $text $F.Chip $fg
    $l.BackColor = $bg
    $l.Padding = New-Object Windows.Forms.Padding(6, 2, 6, 2)
    $l.Margin = New-Object Windows.Forms.Padding(0, 0, 6, 0)
    return $l
}

function Set-Dark($ctrl) {
    $ctrl.BackColor = $C.Input; $ctrl.ForeColor = $C.Text; $ctrl.Font = $F.Body
    if ($ctrl -is [Windows.Forms.TextBox] -or $ctrl -is [Windows.Forms.NumericUpDown]) { $ctrl.BorderStyle = 'FixedSingle' }
}

function New-Row([int]$height) {
    $p = New-Object Windows.Forms.FlowLayoutPanel
    $p.Dock = 'Top'; $p.Height = $height; $p.BackColor = $C.Panel; $p.WrapContents = $false
    $p.Padding = New-Object Windows.Forms.Padding(16, 6, 16, 0)
    return $p
}

function New-FieldLabel([string]$text) {
    $l = New-Text $text $F.Body $C.Dim
    $l.Margin = New-Object Windows.Forms.Padding(0, 6, 6, 0)
    return $l
}

# Controles dibujados por la app (en vez de los de Windows, que se ven de otra época): chips con bordes
# redondeados, interruptores y menús oscuros. Son rectángulos y texto: no pesan más que los de Windows.
if (-not ('L4dToggleTile' -as [type])) {
    Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
public static class L4dDraw {
    public static GraphicsPath Round(Rectangle r, int rad) {
        var p = new GraphicsPath();
        int d = Math.Min(rad * 2, Math.Min(r.Width, r.Height));
        if (d <= 1) { p.AddRectangle(r); return p; }
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }
}
// Chip / pestaña / botón: "Clave  Valor  [n]  v". Active = abierto o elegido.
public class L4dPill : Control {
    // AllValue: el valor que significa "todos". Si el chip está achicado y tiene ese valor, muestra la clave
    // ("Campañas" en vez de un "Todas" que solo no dice de qué).
    public string Key = "", Value = "", Badge = "", Glyph = "", AllValue = "";
    public bool Chevron = true, Active, Compact;
    public Color Fill = Color.Empty, FillActive = Color.Empty, Hover = Color.Empty, Border = Color.Empty, BorderActive = Color.Empty;
    public Color KeyColor = Color.Gray, ValueColor = Color.White, ValueActive = Color.Empty, BadgeFill = Color.Gray, BadgeActive = Color.Empty, BadgeText = Color.White;
    public Font KeyFont, ValueFont, BadgeFont, GlyphFont;
    public int Radius = 0, PadX = 12;
    bool hot;
    const TextFormatFlags TF = TextFormatFlags.SingleLine | TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix;
    public L4dPill() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        Cursor = Cursors.Hand; Height = 32;
    }
    protected override void OnMouseEnter(EventArgs e) { hot = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hot = false; Invalidate(); base.OnMouseLeave(e); }
    static int W(string s, Font f) { return (string.IsNullOrEmpty(s) || f == null) ? 0 : TextRenderer.MeasureText(s, f, new Size(4000, 100), TF).Width; }
    bool ShowKey { get { return !Compact && !string.IsNullOrEmpty(Key); } }
    string Shown { get { return (Compact && AllValue != "" && Value == AllValue && !string.IsNullOrEmpty(Key)) ? Key : Value; } }
    public int Measure() {
        int w = PadX;
        if (Glyph != "") w += W(Glyph, GlyphFont) + (Value != "" ? 6 : 0);
        if (ShowKey) w += W(Key, KeyFont) + 6;
        w += W(Shown, ValueFont);
        if (Badge != "") w += 7 + W(Badge, BadgeFont) + 12;
        if (Chevron) w += 14;
        return w + PadX;
    }
    public void Fit() { Width = Measure(); Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        var g = e.Graphics;
        int rad = Radius >= 0 ? Radius : Height / 2;
        g.SmoothingMode = rad > 0 ? SmoothingMode.AntiAlias : SmoothingMode.None;
        var r = new Rectangle(0, 0, Width - 1, Height - 1);
        Color fill = Active && !FillActive.IsEmpty ? FillActive : (hot && !Hover.IsEmpty ? Hover : Fill);
        Color border = Active && !BorderActive.IsEmpty ? BorderActive : Border;
        using (var p = L4dDraw.Round(r, rad)) {
            if (!fill.IsEmpty) using (var b = new SolidBrush(fill)) g.FillPath(b, p);
            if (!border.IsEmpty) using (var pen = new Pen(border)) g.DrawPath(pen, p);
        }
        int x = PadX;
        var mid = Height / 2;
        Func<string, Font, Color, int> draw = (s, f, c) => {
            var sz = TextRenderer.MeasureText(g, s, f, new Size(4000, 100), TF);
            TextRenderer.DrawText(g, s, f, new Point(x, mid - sz.Height / 2), c, TF);
            return sz.Width;
        };
        Color vc = Active && !ValueActive.IsEmpty ? ValueActive : ValueColor;
        // Solo ícono (la rueda): centrado en el botón, midiendo el dibujo y no la caja del texto
        if (Glyph != "" && Value == "" && !ShowKey && Badge == "" && !Chevron) {
            TextRenderer.DrawText(g, Glyph, GlyphFont, new Rectangle(0, 0, Width, Height), vc, TF | TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
            return;
        }
        if (Glyph != "") x += draw(Glyph, GlyphFont, vc) + (Value != "" ? 6 : 0);
        if (ShowKey) x += draw(Key, KeyFont, KeyColor) + 6;
        if (Shown != "") x += draw(Shown, ValueFont, vc);
        if (Badge != "") {
            x += 7;
            int bw = W(Badge, BadgeFont) + 12, bh = 18;
            var br = new Rectangle(x, mid - bh / 2, bw, bh);
            using (var p = L4dDraw.Round(br, rad > 0 ? bh / 2 : 0)) using (var b = new SolidBrush(Active && !BadgeActive.IsEmpty ? BadgeActive : BadgeFill)) g.FillPath(b, p);
            var sz = TextRenderer.MeasureText(g, Badge, BadgeFont, new Size(4000, 100), TF);
            TextRenderer.DrawText(g, Badge, BadgeFont, new Point(x + (bw - sz.Width) / 2, mid - sz.Height / 2), BadgeText, TF);
            x += bw;
        }
        g.SmoothingMode = SmoothingMode.AntiAlias;   // la flechita sí, suavizada
        if (Chevron) {
            x += 6;
            using (var pen = new Pen(KeyColor, 1.6f)) g.DrawLines(pen, new[] { new PointF(x, mid - 2), new PointF(x + 4, mid + 2), new PointF(x + 8, mid - 2) });
        }
    }
}
// Opción que se prende entera (recuadro con casilla, título y descripción): toda la superficie es clickeable
public class L4dToggleTile : Control {
    public bool On;
    public string Title = "", Desc = "";
    public Font TitleFont, DescFont;
    public Color Fill = Color.Black, FillOn = Color.DarkRed, Hover = Color.Empty, Line = Color.Gray, Accent = Color.Red, Box = Color.Gray, TextColor = Color.White, DimColor = Color.Gray;
    public event EventHandler Toggled;
    bool hot;
    const TextFormatFlags TF = TextFormatFlags.SingleLine | TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix;
    public L4dToggleTile() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        Height = 56; Cursor = Cursors.Hand;
    }
    public void Fit() {
        int w1 = TextRenderer.MeasureText(Title, TitleFont, new Size(4000, 100), TF).Width;
        int w2 = TextRenderer.MeasureText(Desc, DescFont, new Size(4000, 100), TF).Width;
        Width = 14 + 18 + 12 + Math.Max(w1, w2) + 16;
    }
    public void Flip() { On = !On; Invalidate(); if (Toggled != null) Toggled(this, EventArgs.Empty); }
    protected override void OnClick(EventArgs e) { Flip(); base.OnClick(e); }
    protected override void OnMouseEnter(EventArgs e) { hot = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hot = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnPaint(PaintEventArgs e) {
        var g = e.Graphics;
        Color fill = On ? FillOn : (hot && !Hover.IsEmpty ? Hover : Fill);
        using (var b = new SolidBrush(fill)) g.FillRectangle(b, 0, 0, Width, Height);
        using (var pen = new Pen(On ? Accent : Line)) g.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);
        int s = 18, bx = 14, by = (Height - s) / 2;
        if (On) {
            using (var b = new SolidBrush(Accent)) g.FillRectangle(b, bx, by, s, s);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using (var pen = new Pen(Color.White, 2.2f)) g.DrawLines(pen, new[] { new PointF(bx + 4f, by + 9.5f), new PointF(bx + 7.5f, by + 13f), new PointF(bx + 14f, by + 5f) });
            g.SmoothingMode = SmoothingMode.None;
        } else using (var pen = new Pen(Box, 1.5f)) g.DrawRectangle(pen, bx + 0.75f, by + 0.75f, s - 1.5f, s - 1.5f);
        int x = bx + s + 12;
        var s1 = TextRenderer.MeasureText(g, Title, TitleFont, new Size(4000, 100), TF);
        var s2 = TextRenderer.MeasureText(g, Desc, DescFont, new Size(4000, 100), TF);
        int top = (Height - s1.Height - 3 - s2.Height) / 2;
        int tw = Math.Max(10, Width - x - 10);
        TextRenderer.DrawText(g, Title, TitleFont, new Rectangle(x, top, tw, s1.Height + 6), TextColor, TF | TextFormatFlags.EndEllipsis);
        TextRenderer.DrawText(g, Desc, DescFont, new Rectangle(x, top + s1.Height + 3, tw, s2.Height + 6), DimColor, TF | TextFormatFlags.EndEllipsis);
    }
}
// Menús oscuros con el rojo de la app
public class L4dColors : ProfessionalColorTable {
    public Color Bg = Color.Black, Sel = Color.DimGray, Line = Color.Gray;
    public override Color ToolStripDropDownBackground { get { return Bg; } }
    public override Color ImageMarginGradientBegin { get { return Bg; } }
    public override Color ImageMarginGradientMiddle { get { return Bg; } }
    public override Color ImageMarginGradientEnd { get { return Bg; } }
    public override Color MenuBorder { get { return Line; } }
    public override Color MenuItemBorder { get { return Sel; } }
    public override Color MenuItemSelected { get { return Sel; } }
    public override Color MenuItemSelectedGradientBegin { get { return Sel; } }
    public override Color MenuItemSelectedGradientEnd { get { return Sel; } }
    public override Color MenuItemPressedGradientBegin { get { return Sel; } }
    public override Color MenuItemPressedGradientEnd { get { return Sel; } }
    public override Color SeparatorDark { get { return Line; } }
    public override Color SeparatorLight { get { return Bg; } }
    public override Color CheckBackground { get { return Bg; } }
    public override Color CheckSelectedBackground { get { return Sel; } }
    public override Color CheckPressedBackground { get { return Sel; } }
}
public class L4dMenuRenderer : ToolStripProfessionalRenderer {
    public Color Text = Color.White, Dim = Color.Gray, Accent = Color.DarkRed;
    public L4dMenuRenderer(L4dColors c) : base(c) { RoundedEdges = false; }
    protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) { e.TextColor = e.Item.Enabled ? Text : Dim; base.OnRenderItemText(e); }
    protected override void OnRenderArrow(ToolStripArrowRenderEventArgs e) { e.ArrowColor = Dim; base.OnRenderArrow(e); }
    protected override void OnRenderItemCheck(ToolStripItemImageRenderEventArgs e) {
        var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        var r = e.ImageRectangle; int s = 15;
        var box = new Rectangle(r.X + (r.Width - s) / 2, r.Y + (r.Height - s) / 2, s, s);
        using (var b = new SolidBrush(Accent)) g.FillRectangle(b, box);
        using (var pen = new Pen(Color.White, 2f)) g.DrawLines(pen, new[] { new PointF(box.X + 3.5f, box.Y + 7.5f), new PointF(box.X + 6.5f, box.Y + 10.5f), new PointF(box.X + 11.5f, box.Y + 4.5f) });
    }
}
"@
}
$F.Pill = New-GameFont 'Trade Gothic Bold' 11 'Segoe UI Semibold' 9.25
$F.PillKey = New-GameFont 'TradeGothic' 11 'Segoe UI' 9.25
$F.Glyph = New-Object Drawing.Font('Segoe UI Symbol', 13)
$menuColors = New-Object L4dColors
$menuColors.Bg = RGB 30 29 27; $menuColors.Sel = RGB 58 55 51; $menuColors.Line = RGB 66 62 57
$menuRenderer = New-Object L4dMenuRenderer($menuColors)
$menuRenderer.Text = $C.Text; $menuRenderer.Dim = $C.Dim; $menuRenderer.Accent = $C.Accent
[Windows.Forms.ToolStripManager]::Renderer = $menuRenderer   # todos los menús de la app

# Chip de la fila de filtros: "Clave  Valor  v"
function New-FilterChip([string]$key, [string]$value) {
    $p = New-Object L4dPill
    $p.Key = $key; $p.Value = $value
    $p.KeyFont = $F.PillKey; $p.ValueFont = $F.Pill
    $p.KeyColor = $C.Dim; $p.ValueColor = $C.Text
    $p.Fill = $C.Card; $p.Hover = $C.CardHi; $p.FillActive = $C.CardHi
    $p.Border = RGB 66 62 57; $p.BorderActive = $C.Text
    $p.BackColor = $C.Panel; $p.Height = 32
    $p.Margin = New-Object Windows.Forms.Padding(0, 0, 8, 0)
    $p.Fit()
    return $p
}
# Muestra el menú de un chip debajo de él; el chip queda marcado mientras el menú está abierto
$script:menuOwner = @{}
$script:menuClosed = @{ Chip = $null; At = 0 }
function Show-ChipMenu($chip, $menu, [switch]$Up) {
    # Clic en el chip con su menú abierto: Windows cierra el menú al apretar el mouse y el clic llega
    # después al chip. Si ese mismo chip lo acaba de cerrar, el clic era para cerrarlo: no se reabre.
    if ($script:menuClosed.Chip -eq $chip -and ([Environment]::TickCount - $script:menuClosed.At) -lt 300) {
        $script:menuClosed.Chip = $null
        return
    }
    if (-not $script:menuOwner.ContainsKey($menu)) {
        $menu.add_Closed({
                $ch = $script:menuOwner[$this]
                if ($ch) {
                    $ch.Active = $false; $ch.Invalidate()
                    # Solo cuenta si se cerró con el mouse encima del chip (no al elegir una opción ni con Esc)
                    if ($_.CloseReason -eq 'AppClicked' -and $ch.ClientRectangle.Contains($ch.PointToClient([Windows.Forms.Cursor]::Position))) {
                        $script:menuClosed.Chip = $ch; $script:menuClosed.At = [Environment]::TickCount
                    }
                }
            })
    }
    $script:menuOwner[$menu] = $chip
    $chip.Active = $true; $chip.Invalidate()
    # -Up (botones de la barra de abajo): el menú se abre hacia arriba, alineado a la derecha del botón
    if ($Up) { $menu.Show($chip, (New-Object Drawing.Point($chip.Width, -4)), [Windows.Forms.ToolStripDropDownDirection]::AboveLeft) }
    else { $menu.Show($chip, (New-Object Drawing.Point(0, ($chip.Height + 4)))) }
}

# ---------------- ventana ----------------
$form = New-Object Windows.Forms.Form
$form.Text = 'Queue 4 Dead'
$form.Size = New-Object Drawing.Size(1120, 780)
if ($Screenshot -and $env:L4D2_SHOT_SIZE -match '^(\d+)x(\d+)$') { $form.Size = New-Object Drawing.Size([int]$Matches[1], [int]$Matches[2]) }   # pruebas
$form.MinimumSize = New-Object Drawing.Size(860, 520)
$form.StartPosition = 'CenterScreen'
$form.BackColor = $C.Bg; $form.ForeColor = $C.Text; $form.Font = $F.Body

# Encabezado
$header = New-Object Windows.Forms.Panel
$header.Dock = 'Top'; $header.Height = 84; $header.BackColor = $C.Panel
$header.Width = $form.ClientSize.Width   # ancho real antes de anclar cosas a la derecha
$header.BackgroundImageLayout = 'None'
# Nombre: "QUEUE 4 DEAD" con el 4 en rojo (tres textos juntos en un panel transparente)
$title = New-Object Windows.Forms.Panel
$title.BackColor = [Drawing.Color]::Transparent
$tx = 0; $th = 0
foreach ($part in @(@('QUEUE', $C.Text), @('4', $C.AccentHi), @('DEAD', $C.Text))) {
    $l = New-Text $part[0] $F.Title $part[1]
    $l.UseCompatibleTextRendering = $true   # Stubble solo se dibuja bien con GDI+
    $l.BackColor = [Drawing.Color]::Transparent
    $l.Location = New-Object Drawing.Point($tx, 0)
    $title.Controls.Add($l)
    $tx += $l.PreferredWidth - 4; $th = [math]::Max($th, $l.PreferredHeight)
}
$title.Size = New-Object Drawing.Size(($tx + 4), $th)
$title.Location = New-Object Drawing.Point(16, 22)
$btnSearch = New-FlatButton (Get-UiText (L "Buscar")) $C.Accent $C.AccentHi 132 38
# "Actualizar la lista sola" vive en el menú de ajustes; la casilla queda como dato (no se muestra)
$chkAuto = New-Object Windows.Forms.CheckBox
$chkAuto.Checked = [bool]$settings.AutoRefresh
# Que buscar: partidas en curso (servers) o salas de espera (lobbies de Steam). Pestañas con la cantidad.
function New-TabPill([string]$text, [string]$view) {
    $p = New-Object L4dPill
    $p.Value = Get-UiText $text; $p.Tag = $view; $p.Chevron = $false
    $p.ValueFont = $F.Btn; $p.BadgeFont = $F.Chip
    $p.ValueColor = $C.Dim; $p.ValueActive = $C.Text
    $p.Fill = [Drawing.Color]::FromArgb(170, $C.Input); $p.Hover = $C.Card; $p.FillActive = $C.CardHi; $p.BorderActive = $C.Accent
    $p.BadgeFill = $C.CardHi; $p.BadgeActive = $C.Accent; $p.BadgeText = $C.Text
    $p.Height = 36; $p.PadX = 14
    $p.BackColor = [Drawing.Color]::Transparent
    $p.Fit()
    return $p
}
$btnViewServers = New-TabPill (L "Partidas en curso") 'servers'
$btnViewLobbies = New-TabPill (L "Salas de espera") 'lobbies'
# Ajustes (rueda): actualizar sola, actualizaciones, idioma
$btnGear = New-Object L4dPill
$btnGear.Glyph = [string][char]0x2699; $btnGear.GlyphFont = $F.Glyph; $btnGear.Chevron = $false
$btnGear.ValueColor = $C.Text; $btnGear.Fill = [Drawing.Color]::FromArgb(170, $C.Input); $btnGear.Hover = $C.Card; $btnGear.FillActive = $C.CardHi
$btnGear.Border = RGB 66 62 57; $btnGear.BorderActive = $C.Text
$btnGear.Size = New-Object Drawing.Size(38, 38); $btnGear.PadX = 9
$btnGear.BackColor = [Drawing.Color]::Transparent
$script:titleX = 16
# Encabezado de izquierda a derecha: logo, título, pestañas ... ajustes, Buscar. Si no entra todo, primero
# se esconde el título y después las pestañas se acortan ("Partidas" / "Salas").
function Update-HeaderLayout {
    $mid = [int](($header.Height - 14) / 2)   # los últimos 14 px son el borde rasgado
    $btnSearch.Location = New-Object Drawing.Point(($header.ClientSize.Width - 16 - $btnSearch.Width), ($mid - [int]($btnSearch.Height / 2)))
    $btnGear.Location = New-Object Drawing.Point(($btnSearch.Left - 8 - $btnGear.Width), ($mid - [int]($btnGear.Height / 2)))
    $limit = $btnGear.Left - 16
    foreach ($short in $false, $true) {
        $btnViewServers.Value = Get-UiText $(if ($short) { (L "Partidas") } else { (L "Partidas en curso") })
        $btnViewLobbies.Value = Get-UiText $(if ($short) { (L "Salas") } else { (L "Salas de espera") })
        $btnViewServers.Fit(); $btnViewLobbies.Fit()
        $tabsW = $btnViewServers.Width + 4 + $btnViewLobbies.Width
        $title.Visible = ($script:titleX + $title.Width + 24 + $tabsW) -le $limit
        $x = if ($title.Visible) { $script:titleX + $title.Width + 24 } else { $script:titleX }
        if ($x + $tabsW -le $limit) { break }
    }
    $btnViewServers.Location = New-Object Drawing.Point($x, ($mid - [int]($btnViewServers.Height / 2)))
    $btnViewLobbies.Location = New-Object Drawing.Point(($btnViewServers.Right + 4), $btnViewServers.Top)
}
# Qué modo de juego se busca (uno a la vez, en las dos pestañas): versus, versus realista, versus
# supervivencia o búsqueda. Al cambiarlo se vuelve a buscar.
$script:game = if ($gameModes.Contains([string]$settings.Game)) { [string]$settings.Game } else { 'versus' }
if ($Screenshot -and $env:L4D2_GAME -and $gameModes.Contains($env:L4D2_GAME)) { $script:game = $env:L4D2_GAME }   # pruebas
$menuGame = New-Object Windows.Forms.ContextMenuStrip
$menuGame.ShowCheckMargin = $true; $menuGame.ShowImageMargin = $false
$gameItems = [ordered]@{}
foreach ($k in $gameModes.Keys) {
    $it = New-Object Windows.Forms.ToolStripMenuItem((L $gameModes[$k]))
    $it.Tag = $k
    $it.add_Click({ Set-Game ([string]$this.Tag) })
    [void]$menuGame.Items.Add($it)
    $gameItems[$k] = $it
}
# Menú de ajustes (la rueda)
$menuGear = New-Object Windows.Forms.ContextMenuStrip
$menuGear.ShowCheckMargin = $true; $menuGear.ShowImageMargin = $false
$itemAuto = New-Object Windows.Forms.ToolStripMenuItem((L "Actualizar la lista sola"))
$itemAuto.CheckOnClick = $true; $itemAuto.Checked = $chkAuto.Checked
$itemAuto.ToolTipText = (L "Al volver a esta ventana (si la lista tiene más de 2 min) y al salir de una partida o sala.")
$itemAuto.add_CheckedChanged({ $chkAuto.Checked = $itemAuto.Checked })
$itemAutoUpd = New-Object Windows.Forms.ToolStripMenuItem((L "Actualizarse sola al abrir"))
$itemAutoUpd.CheckOnClick = $true; $itemAutoUpd.Checked = $settings.AutoUpdate -ne $false
$itemAutoUpd.ToolTipText = (L "Instala las versiones nuevas de la app apenas la abrís.")
$itemAutoUpd.add_CheckedChanged({ $settings.AutoUpdate = $itemAutoUpd.Checked })
$itemLang = New-Object Windows.Forms.ToolStripMenuItem((L "Idioma"))
foreach ($lg in @(@('es', 'Español'), @('en', 'English'))) {
    $li = New-Object Windows.Forms.ToolStripMenuItem($lg[1])
    $li.Tag = $lg[0]; $li.Checked = $lg[0] -eq $script:lang; $li.Enabled = $lg[0] -ne 'pt'
    # Cambiar de idioma reinicia la app (los textos se arman una vez, al abrir)
    $li.add_Click({
            if ($this.Tag -eq $script:lang) { return }
            $settings.Language = [string]$this.Tag
            Write-AppLog "Idioma: $($this.Tag)"
            Restart-App
        })
    [void]$itemLang.DropDownItems.Add($li)
}
$itemCheckUpd = New-Object Windows.Forms.ToolStripMenuItem((L "Buscar actualizaciones"))
$itemCheckUpd.add_Click({ Request-Update -Manual })
$itemVersion = New-Object Windows.Forms.ToolStripMenuItem(((L "Versión {0}") -f $AppVersion))
$itemVersion.Enabled = $false
$itemFan = New-Object Windows.Forms.ToolStripMenuItem((L "Herramienta de fans, sin relación con Valve"))
$itemFan.Enabled = $false
$itemCondebug = New-Object Windows.Forms.ToolStripMenuItem((L "Aviso al instante de lugar libre"))
$itemCondebug.ToolTipText = (L "Tu grupo se entera en el momento cuando alguien se va del server en el que estás.")
$itemCondebug.add_Click({ Show-CondebugSetup })
$menuGear.add_Opening({ $itemCondebug.Checked = $script:condebugOn })
[void]$menuGear.Items.AddRange([Windows.Forms.ToolStripItem[]]@($itemAuto, $itemAutoUpd, $itemCondebug, $itemLang, (New-Object Windows.Forms.ToolStripSeparator), $itemCheckUpd, $itemVersion, $itemFan))

# Donaciones (botón "Apoyar" de la barra de abajo): Cafecito (Argentina, en pesos) y Ko-fi (resto del mundo)
$menuSupport = New-Object Windows.Forms.ContextMenuStrip
$menuSupport.ShowCheckMargin = $false; $menuSupport.ShowImageMargin = $false
$supportHead = New-Object Windows.Forms.ToolStripMenuItem((L "Es gratis y lo va a seguir siendo. Si te sirve, invitame un café:"))
$supportHead.Enabled = $false
[void]$menuSupport.Items.Add($supportHead)
$supportLinks = @(@('Cafecito', 'https://cafecito.app/ezche'), @('Ko-fi', 'https://ko-fi.com/ezche'))
if ($script:lang -ne 'es') { [array]::Reverse($supportLinks) }   # en inglés, Ko-fi primero
foreach ($sl in $supportLinks) {
    $si = New-Object Windows.Forms.ToolStripMenuItem($sl[0])
    $si.Tag = $sl[1]
    $si.add_Click({
            Write-AppLog "Apoyar: $($this.Tag)"
            try { Start-Process ([string]$this.Tag) } catch { $status.Text = [string]$this.Tag }
        })
    [void]$menuSupport.Items.Add($si)
}
# --- reportar un problema ---
# Manda el texto del jugador y el final de eventos.log a un intermediario en Cloudflare (q4d-reports), que lo pasa
# a un canal privado de Discord. Solo sale si el jugador toca Enviar. Si no se puede mandar (sin internet), queda
# guardado en reporte-pendiente.json y se manda solo la próxima vez que se abre la app.
$script:reportUrl = if ($env:L4D2_REPORT_URL) { $env:L4D2_REPORT_URL } else { 'https://q4d-reports.q4d-reports.workers.dev/report' }
$reportPendingFile = if ($Screenshot) { "$Screenshot.pendiente.json" } else { Join-Path $here 'reporte-pendiente.json' }
function Read-SharedText([string]$path) {
    # eventos.log puede estar abierto para escribir: se lee sin trabarlo
    $fs = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
    try { return (New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)).ReadToEnd() } finally { $fs.Dispose() }
}
function Get-ReportLog {
    $max = 600 * 1024
    $txt = ''
    try { if (Test-Path $logFile) { $txt = Read-SharedText $logFile } } catch {}
    $old = Join-Path $here 'eventos.anterior.log'
    if ($txt.Length -lt $max -and (Test-Path $old)) { try { $txt = (Read-SharedText $old) + $txt } catch {} }
    if ($txt.Length -gt $max) { $txt = $txt.Substring($txt.Length - $max) }
    return $txt
}
function New-ReportJson([string]$msg, [bool]$withLog) {
    $os = ''; try { $os = [Environment]::OSVersion.Version.ToString() } catch {}
    $pc = ([string]$settings.ClientId) -replace '[^0-9a-fA-F]', ''
    $pc = if ($pc.Length -ge 8) { $pc.Substring(0, 8) } else { $pc }
    $o = [ordered]@{ v = "$AppVersion"; lang = $script:lang; pc = $pc; os = $os; msg = $msg; log = $(if ($withLog) { Get-ReportLog } else { '' }) }
    return ($o | ConvertTo-Json -Compress)
}
function Send-Report([string]$json, [switch]$Pending) {
    if ($script:busy['report']) { if (-not $Pending) { $status.Text = (L "Ya estoy mandando un reporte.") }; return }
    $script:reportJson = $json; $script:reportIsPending = [bool]$Pending
    if (-not $Pending) { $status.Text = (L "Mandando el reporte...") }
    Start-Async 'report' {
        param($url, $json)
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $bytes = [Text.Encoding]::UTF8.GetBytes($json)
        try {
            $r = Invoke-WebRequest $url -Method Post -Body $bytes -ContentType 'application/json; charset=utf-8' -Headers @{ 'X-Q4D' = '1' } -UseBasicParsing -TimeoutSec 30
            [pscustomobject]@{ Code = [int]$r.StatusCode; Err = '' }
        } catch {
            $code = 0; try { $code = [int]$_.Exception.Response.StatusCode } catch {}
            [pscustomobject]@{ Code = $code; Err = $_.Exception.Message }
        }
    } @($script:reportUrl, $json) {
        param($res, $err)
        $r = Get-First $res
        $code = if ($r) { [int]$r.Code } else { 0 }
        $why = if ($r -and $r.Err) { $r.Err } else { $err }
        $pend = $script:reportIsPending
        if ($code -eq 200) {
            Write-AppLog "Reporte enviado$(if ($pend) { ' (el que había quedado pendiente)' })."
            Remove-Item $reportPendingFile -ErrorAction SilentlyContinue
            if (-not $pend) { $status.Text = (L "¡Gracias! Tu reporte llegó.") }
        } elseif ($code -eq 400 -or $code -eq 413) {
            Write-AppLog "El reporte fue rechazado ($code): no lo reintento."
            Remove-Item $reportPendingFile -ErrorAction SilentlyContinue
        } else {
            Write-AppLog "No pude mandar el reporte ($code $why): queda guardado para la próxima."
            try { [IO.File]::WriteAllText($reportPendingFile, $script:reportJson, (New-Object Text.UTF8Encoding($false))) } catch {}
            if (-not $pend) { $status.Text = (L "No pude mandar el reporte ahora: lo mando solo la próxima vez que abras la app.") }
        }
    }
}
# Ventana para escribir el reporte. Devuelve sus partes (así las pruebas la pueden dibujar sin abrirla)
function New-ReportDialog {
    $d = New-Object Windows.Forms.Form
    $d.Text = (L "Reportar un problema"); $d.FormBorderStyle = 'FixedDialog'; $d.MaximizeBox = $false; $d.MinimizeBox = $false
    $d.StartPosition = 'CenterParent'; $d.ShowInTaskbar = $false; $d.BackColor = $C.Panel; $d.ForeColor = $C.Text
    $d.ClientSize = New-Object Drawing.Size(480, 380)
    if ($form.Icon) { $d.Icon = $form.Icon }
    $title = New-Text (Get-UiText (L "Reportar un problema")) $F.H $C.Text
    $title.Location = New-Object Drawing.Point(20, 16)
    $info = New-Text (L "Contame qué pasó y qué esperabas que pasara. Cuanto más detalle, mejor.") $F.Body $C.Dim
    $info.AutoSize = $false; $info.Size = New-Object Drawing.Size(440, 40); $info.Location = New-Object Drawing.Point(20, 52)
    $box = New-Object Windows.Forms.TextBox
    $box.Multiline = $true; $box.ScrollBars = 'Vertical'; $box.MaxLength = 2000; $box.AcceptsReturn = $true
    Set-Dark $box
    $box.Location = New-Object Drawing.Point(20, 94); $box.Size = New-Object Drawing.Size(440, 140)
    $chk = New-Object Windows.Forms.CheckBox
    $chk.Text = (L "Adjuntar el registro de la app (recomendado)"); $chk.Checked = $true; $chk.AutoSize = $true
    $chk.Font = $F.Small; $chk.ForeColor = $C.Text; $chk.BackColor = $C.Panel; $chk.Location = New-Object Drawing.Point(20, 246)
    $priv = New-Text (L "El registro dice qué vio y qué hizo la app: incluye tu nombre de Steam, el de tus amigos del grupo y los servers a los que entraste.") $F.Small $C.Dim
    $priv.AutoSize = $false; $priv.Size = New-Object Drawing.Size(440, 36); $priv.Location = New-Object Drawing.Point(20, 272)
    $lnk = New-Object Windows.Forms.LinkLabel
    $lnk.Text = (L "Ver qué se envía"); $lnk.AutoSize = $true; $lnk.Font = $F.Small
    $lnk.LinkColor = $C.Blue; $lnk.ActiveLinkColor = $C.Text; $lnk.BackColor = $C.Panel; $lnk.Location = New-Object Drawing.Point(20, 312)
    $lnk.add_LinkClicked({ try { if (Test-Path $logFile) { Start-Process notepad.exe -ArgumentList "`"$logFile`"" } } catch {} })
    $send = New-FlatButton (L "Enviar") $C.Accent $C.AccentHi 120 34
    $send.Location = New-Object Drawing.Point(340, 330)
    $cancel = New-FlatButton (L "Cancelar") $C.Card $C.CardHi 110 34
    $cancel.Location = New-Object Drawing.Point(220, 330)
    $cancel.DialogResult = 'Cancel'; $d.CancelButton = $cancel
    $send.add_Click({
            $dd = $this.FindForm()
            $p = $dd.Tag
            if (-not $p.Box.Text.Trim() -and -not $p.Chk.Checked) { $p.Box.Focus(); return }
            $dd.DialogResult = 'OK'; $dd.Close()
        })
    $d.Controls.AddRange(@($title, $info, $box, $chk, $priv, $lnk, $cancel, $send))
    $d.Tag = @{ Box = $box; Chk = $chk }
    return $d
}
function Show-ReportDialog {
    $d = New-ReportDialog
    try {
        if ($d.ShowDialog($form) -ne 'OK') { return }
        $p = $d.Tag
        Write-AppLog "Reporte: el jugador tocó Enviar (registro adjunto: $($p.Chk.Checked))."
        Send-Report (New-ReportJson $p.Box.Text.Trim() $p.Chk.Checked)
    } finally { $d.Dispose() }
}
# Un reporte que no se pudo mandar se reintenta solo, unos segundos después de abrir la app
$reportRetry = New-Object Windows.Forms.Timer
$reportRetry.Interval = 8000
$reportRetry.add_Tick({
        $this.Stop()
        if ($Screenshot -or -not (Test-Path $reportPendingFile)) { return }
        try { $j = [IO.File]::ReadAllText($reportPendingFile); if ($j) { Send-Report $j -Pending } } catch {}
    })
$reportRetry.Start()

$btnGear.add_Click({ Show-ChipMenu $btnGear $menuGear })
function Update-GameButton {
    $short = @{ versus = 'Versus'; mutation12 = (L "Versus realista"); mutation15 = (L "Versus supervivencia"); scavenge = (L "Búsqueda") }
    $chipGame.Value = $short[$script:game]; $chipGame.Fit()
    foreach ($k in $gameItems.Keys) { $gameItems[$k].Checked = $k -eq $script:game }
}

# Fondo del encabezado con arte del juego (mapas\ui_*.png, se extraen la primera vez): una franja del
# fondo del menu oscurecida, el logo a la izquierda y el borde rasgado abajo.
function Get-UiImage([string]$name) {
    $p = Join-Path $mapDir "$name.png"
    if (-not (Test-Path $p)) { return $null }
    try { return [Drawing.Image]::FromStream((New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($p)))) } catch { return $null }
}
# Logo de la app: los lugares de una partida, tres ocupados y el que queda libre (en rojo) es el tuyo.
# $grid = 2x2 (ícono); si no, en fila (encabezado). $x,$y,$sq = esquina y lado de cada cuadrado.
function Draw-SlotsMark($g, [single]$x, [single]$y, [single]$sq, [switch]$Grid) {
    $fill = New-Object Drawing.SolidBrush($C.Text)
    $step = $sq * 28 / 22
    $boxes = if ($Grid) { @(@(0, 0), @(1, 0), @(0, 1), @(1, 1)) } else { @(@(0, 0), @(1, 0), @(2, 0), @(3, 0)) }
    for ($i = 0; $i -lt 4; $i++) {
        $bx = $x + $boxes[$i][0] * $step; $by = $y + $boxes[$i][1] * $step
        if ($i -lt 3) { $g.FillRectangle($fill, $bx, $by, $sq, $sq) }
        else {
            $w = [math]::Max(1.5, $sq * 4 / 22)
            $pen = New-Object Drawing.Pen($C.AccentHi, $w)
            $pen.Alignment = 'Inset'
            $g.DrawRectangle($pen, $bx, $by, $sq, $sq)
            $pen.Dispose()
        }
    }
    $fill.Dispose()
}
function Update-HeaderArt {
    $bg = Get-UiImage 'ui_bg'; $edge = Get-UiImage 'ui_edge'
    $W = 2560; $H = $header.Height
    $bmp = New-Object Drawing.Bitmap($W, $H)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'AntiAlias'
    $g.Clear($C.Panel)
    if ($bg) {
        # Franja del cielo/horizonte del fondo del menu, a lo ancho
        $scale = $W / $bg.Width
        $src = New-Object Drawing.RectangleF(0, ($bg.Height * 0.36), $bg.Width, ($H / $scale))
        $g.DrawImage($bg, (New-Object Drawing.RectangleF(0, 0, $W, $H)), $src, 'Pixel')
        $shade = New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Point(0, 0)), (New-Object Drawing.Point(1400, 0)), ([Drawing.Color]::FromArgb(235, $C.Panel)), ([Drawing.Color]::FromArgb(200, $C.Panel)))
        $g.FillRectangle($shade, 0, 0, $W, $H)
    }
    if ($edge) {
        # Borde rasgado (blanco en el juego) pintado del color de la fila de abajo
        $ia = New-Object Drawing.Imaging.ImageAttributes
        $cm = New-Object Drawing.Imaging.ColorMatrix
        $cm.Matrix00 = 0; $cm.Matrix11 = 0; $cm.Matrix22 = 0
        $cm.Matrix40 = $C.Panel.R / 255; $cm.Matrix41 = $C.Panel.G / 255; $cm.Matrix42 = $C.Panel.B / 255
        $ia.SetColorMatrix($cm)
        $eh = 16
        for ($x = 0; $x -lt $W; $x += 1024) {
            $g.DrawImage($edge, (New-Object Drawing.Rectangle($x, ($H - $eh), 1024, $eh)), 0, 0, $edge.Width, $edge.Height, 'Pixel', $ia)
        }
    }
    $sq = 16; $lw = [int]($sq * (3 * 28 / 22 + 1))
    $g.SmoothingMode = 'None'
    Draw-SlotsMark $g 20 ([int](($H - 14 - $sq) / 2)) $sq
    $lw += 4
    $g.Dispose()
    $header.BackgroundImage = $bmp
    $script:titleX = 28 + $lw
    $title.Location = New-Object Drawing.Point($script:titleX, [int](($H - 14 - $title.Height) / 2))   # centrado sobre el borde rasgado
    Update-HeaderLayout
}
$tips = New-Object Windows.Forms.ToolTip
$tips.SetToolTip($btnViewServers, (L "Servers con una partida ya empezada y lugar libre"))
$tips.SetToolTip($btnViewLobbies, (L "Salas que todavía no arrancaron, como las del buscador del juego"))
$tips.SetToolTip($btnGear, (L "Ajustes: actualizar sola, actualizaciones e idioma"))
$header.Controls.AddRange(@($title, $btnViewServers, $btnViewLobbies, $btnGear, $btnSearch))
Update-HeaderLayout
Update-HeaderArt
$header.add_Resize({ Update-HeaderLayout })

# Ícono de la app: el logo (los cuatro lugares, en 2x2) sobre un cuadrado oscuro, así se ve igual
# en barras de tareas claras y oscuras. Dibujo propio, nada sacado del juego.
# Se arma una vez en varios tamaños (mapas\q4d.ico) y se usa en la ventana y la barra de tareas.
function New-AppIconImage([int]$size) {
    $bmp = New-Object Drawing.Bitmap($size, $size)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'None'; $g.PixelOffsetMode = 'Half'
    $g.Clear($C.Panel)
    # Medidas del diseño en una grilla de 120: cuadrados de 44, separados 12, con 10 de margen
    $u = $size / 120.0
    $sq = [math]::Round(44 * $u); $gap = [math]::Max(1, [math]::Round(12 * $u))
    $m = [math]::Floor(($size - 2 * $sq - $gap) / 2)
    $fill = New-Object Drawing.SolidBrush($C.Text)
    $g.FillRectangle($fill, $m, $m, $sq, $sq)
    $g.FillRectangle($fill, ($m + $sq + $gap), $m, $sq, $sq)
    $g.FillRectangle($fill, $m, ($m + $sq + $gap), $sq, $sq)
    $w = [math]::Max(1, [math]::Round(8 * $u))
    $pen = New-Object Drawing.Pen($C.AccentHi, $w); $pen.Alignment = 'Inset'
    $g.DrawRectangle($pen, ($m + $sq + $gap), ($m + $sq + $gap), ($sq - 1), ($sq - 1))
    $pen.Dispose(); $fill.Dispose()
    $g.Dispose()
    return $bmp
}
function Get-AppIcon {
    $ico = Join-Path $mapDir 'q4d.ico'
    if (-not (Test-Path $ico)) {
        try {
            # .ico con una imagen PNG por tamaño
            $sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256
            $pngs = foreach ($sz in $sizes) {
                $im = New-AppIconImage $sz
                $ms = New-Object IO.MemoryStream
                if ($sz -ge 256) { $im.Save($ms, [Drawing.Imaging.ImageFormat]::Png) }
                else {
                    # Formato clásico (BMP de 32 bits + máscara), que entiende todo Windows y .NET
                    $bd = $im.LockBits((New-Object Drawing.Rectangle(0, 0, $sz, $sz)), 'ReadOnly', 'Format32bppArgb')
                    $px = New-Object byte[] ($bd.Stride * $sz)
                    [Runtime.InteropServices.Marshal]::Copy($bd.Scan0, $px, 0, $px.Length)
                    $im.UnlockBits($bd)
                    $w2 = New-Object IO.BinaryWriter($ms)
                    $w2.Write([uint32]40); $w2.Write([int32]$sz); $w2.Write([int32]($sz * 2)); $w2.Write([uint16]1); $w2.Write([uint16]32)
                    $w2.Write([uint32]0); $w2.Write([uint32]0); $w2.Write([int32]0); $w2.Write([int32]0); $w2.Write([uint32]0); $w2.Write([uint32]0)
                    for ($y = $sz - 1; $y -ge 0; $y--) { $w2.Write($px, $y * $bd.Stride, $sz * 4) }
                    $w2.Write((New-Object byte[] ([math]::Ceiling($sz / 32) * 4 * $sz)))
                    $w2.Flush()
                }
                $im.Dispose()
                , $ms.ToArray()
            }
            $out = New-Object IO.MemoryStream
            $bw = New-Object IO.BinaryWriter($out)
            $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
            $offset = 6 + 16 * $sizes.Count
            for ($i = 0; $i -lt $sizes.Count; $i++) {
                $d = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }
                $bw.Write([byte]$d); $bw.Write([byte]$d); $bw.Write([byte]0); $bw.Write([byte]0)
                $bw.Write([uint16]1); $bw.Write([uint16]32)
                $bw.Write([uint32]$pngs[$i].Length); $bw.Write([uint32]$offset)
                $offset += $pngs[$i].Length
            }
            foreach ($p in $pngs) { $bw.Write($p) }
            $bw.Flush()
            [IO.File]::WriteAllBytes($ico, $out.ToArray())
        } catch { Write-AppLog "No pude armar el ícono: $($_.Exception.Message)"; return $null }
    }
    try { return New-Object Drawing.Icon((New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($ico)))) } catch { return $null }
}
function Update-AppIcon { $i = Get-AppIcon; if ($i) { $form.Icon = $i; Update-Shortcut } }

# Acceso directo "Queue 4 Dead" al lado del .bat: con el ícono de la app (a un .bat no se le puede
# cambiar el ícono), abre sin que parpadee la ventana negra y lleva la misma identidad que la ventana, así
# se puede anclar a la barra de tareas como corresponde. Se rehace si falta o si la carpeta cambió de lugar.
if (-not ('L4dShortcut' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class L4dShortcut {
    [ComImport, Guid("000214F9-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellLinkW {
        void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder f, int n, IntPtr fd, uint fl);
        void GetIDList(out IntPtr p); void SetIDList(IntPtr p);
        void GetDescription([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n);
        void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string s);
        void GetWorkingDirectory([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n);
        void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string s);
        void GetArguments([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n);
        void SetArguments([MarshalAs(UnmanagedType.LPWStr)] string s);
        void GetHotkey(out short k); void SetHotkey(short k);
        void GetShowCmd(out int c); void SetShowCmd(int c);
        void GetIconLocation([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int n, out int i);
        void SetIconLocation([MarshalAs(UnmanagedType.LPWStr)] string s, int i);
        void SetRelativePath([MarshalAs(UnmanagedType.LPWStr)] string s, uint r);
        void Resolve(IntPtr h, uint fl);
        void SetPath([MarshalAs(UnmanagedType.LPWStr)] string s);
    }
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
        void GetCount(out uint c); void GetAt(uint i, out PropKey k);
        void GetValue(ref PropKey k, out PropVar v); void SetValue(ref PropKey k, ref PropVar v); void Commit();
    }
    [ComImport, Guid("0000010b-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPersistFile {
        void GetClassID(out Guid g); [PreserveSig] int IsDirty();
        void Load([MarshalAs(UnmanagedType.LPWStr)] string f, uint m);
        void Save([MarshalAs(UnmanagedType.LPWStr)] string f, bool remember);
        void SaveCompleted([MarshalAs(UnmanagedType.LPWStr)] string f);
        void GetCurFile([MarshalAs(UnmanagedType.LPWStr)] out string f);
    }
    [StructLayout(LayoutKind.Sequential)] struct PropKey { public Guid fmtid; public uint pid; }
    [StructLayout(LayoutKind.Sequential)] struct PropVar { public ushort vt; public ushort r1, r2, r3; public IntPtr p; public IntPtr p2; }
    [ComImport, Guid("00021401-0000-0000-C000-000000000046")] class ShellLink { }

    public static void Save(string lnk, string target, string args, string workDir, string icon, string desc, string appId, int showCmd) {
        var link = (IShellLinkW)new ShellLink();
        link.SetPath(target); link.SetArguments(args); link.SetWorkingDirectory(workDir);
        link.SetIconLocation(icon, 0); link.SetDescription(desc); link.SetShowCmd(showCmd);
        var store = (IPropertyStore)link;
        var key = new PropKey { fmtid = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), pid = 5 };
        var v = new PropVar { vt = 31, p = Marshal.StringToCoTaskMemUni(appId) };
        try { store.SetValue(ref key, ref v); store.Commit(); } finally { Marshal.FreeCoTaskMem(v.p); }
        ((IPersistFile)link).Save(lnk, true);
        Marshal.ReleaseComObject(link);
    }
    public static string ReadArgs(string lnk) {
        var link = (IShellLinkW)new ShellLink();
        ((IPersistFile)link).Load(lnk, 0);
        var sb = new StringBuilder(2048); link.GetArguments(sb, sb.Capacity);
        Marshal.ReleaseComObject(link);
        return sb.ToString();
    }
}
"@
}
# Además va una copia en el menú Inicio: al anclar a Inicio, Windows busca el ícono de una app con identidad
# propia (AppUserModelID) en un acceso directo del menú Inicio; sin esa copia el mosaico queda sin ícono.
# De paso la app aparece en la lista de Inicio y en la búsqueda ("buscador").
function Update-Shortcut {
    if ($Screenshot -or $env:L4D2_TEST_NOGROUP) { return }
    $ico = Join-Path $mapDir 'q4d.ico'
    if (-not (Test-Path $ico)) { return }
    $finderPath = Join-Path $here 'finder.ps1'
    $lnkArgs = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$finderPath`""
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $startMenu = [Environment]::GetFolderPath('Programs')
    # Nombre viejo: se borra (el nuevo se llama como la app)
    foreach ($old in @((Join-Path $here 'Buscador de versus.lnk'), $(if ($startMenu) { Join-Path $startMenu 'Buscador de versus.lnk' }), (Join-Path $mapDir 'app.ico'))) {
        if ($old -and (Test-Path $old)) { try { Remove-Item $old -Force; Write-AppLog "Archivo viejo borrado: $old" } catch {} }
    }
    $changed = $false
    foreach ($lnk in @((Join-Path $here 'Queue 4 Dead.lnk'), $(if ($startMenu) { Join-Path $startMenu 'Queue 4 Dead.lnk' }))) {
        if (-not $lnk) { continue }
        try {
            if ((Test-Path $lnk) -and ([L4dShortcut]::ReadArgs($lnk) -eq $lnkArgs)) { continue }
            # 7 = arranca minimizada: la consola de PowerShell no llega a verse antes de esconderse
            [L4dShortcut]::Save($lnk, $ps, $lnkArgs, $here, $ico, (L "Queue 4 Dead: el server browser potenciado para Left 4 Dead 2"), 'L4D2.BuscadorDeVersus', 7)   # el ID queda igual: Windows la sigue reconociendo como la misma app
            Write-AppLog "Acceso directo creado: $lnk"
            $changed = $true
        } catch { Write-AppLog "No pude crear el acceso directo ${lnk}: $($_.Exception.Message)" }
    }
    # Windows guarda el ícono de la barra de tareas en una caché: si cambió el acceso directo, que la refresque
    if ($changed) { try { Start-Process ie4uinit.exe -ArgumentList '-show' -WindowStyle Hidden } catch {} }
}
Update-AppIcon

# Lanzador con el nombre nuevo: "Buscar versus.bat" pasa a ser "Queue 4 Dead.bat". Lo escribe la app
# (no viene en la actualización) y borra el viejo; los accesos directos no usan el .bat, así que no cambian.
function Update-Launcher {
    if ($Screenshot -or $env:L4D2_TEST_NOGROUP) { return }
    $new = Join-Path $here 'Queue 4 Dead.bat'
    try {
        if (-not (Test-Path $new)) {
            [IO.File]::WriteAllText($new, "@echo off`r`nstart `"`" powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"%~dp0finder.ps1`"`r`n", (New-Object Text.ASCIIEncoding))
            Write-AppLog "Lanzador creado: $new"
        }
        $old = Join-Path $here 'Buscar versus.bat'
        if (Test-Path $old) { Remove-Item $old -Force; Write-AppLog "Archivo viejo borrado: $old" }
    } catch { Write-AppLog "No pude renombrar el lanzador: $($_.Exception.Message)" }
}
Update-Launcher

# Filtros
$numParty = New-Object Windows.Forms.NumericUpDown
$numParty.Minimum = 1; $numParty.Maximum = 4; $numParty.Width = 48
$numParty.Value = 1   # no se muestra: lo maneja el grupo (Update-Group); arranca en 1 = solo vos
# "Somos" es solo texto: el tamaño del grupo se calcula solo con quienes te siguen
$lblParty = New-Text (L "1  (solo vos)") $F.Body $C.Text
$lblParty.Margin = New-Object Windows.Forms.Padding(0, 6, 0, 0)
function Update-PartyLabel {
    $n = if ($script:groupCount -gt 0) { [int]$script:groupCount } else { [int]$numParty.Value }
    $lblParty.Text = if ($n -le 1) { (L "1  (solo vos)") } else { "$n" }
}
$numPing = New-Object Windows.Forms.NumericUpDown
$numPing.Minimum = 20; $numPing.Maximum = 400; $numPing.Increment = 10; $numPing.Width = 64
$numPing.Value = [math]::Min(400, [math]::Max(20, [int]$settings.MaxPing)); Set-Dark $numPing
$chkBig = New-Object Windows.Forms.CheckBox
$chkBig.Text = (L "Incluir servers de más de 8"); $chkBig.AutoSize = $true; $chkBig.ForeColor = $C.Text
$chkBig.Checked = $IncludeBig.IsPresent; $chkBig.Margin = New-Object Windows.Forms.Padding(24, 5, 0, 0)
# Por defecto no se muestran: oficiales sin sala publica (casi siempre "solo amigos") y mutaciones
$chkFriendsOnly = New-Object Windows.Forms.CheckBox
$chkFriendsOnly.Text = (L "Incluir solo amigos"); $chkFriendsOnly.AutoSize = $true; $chkFriendsOnly.ForeColor = $C.Text
$chkFriendsOnly.Checked = [bool]$settings.IncludeFriendsOnly; $chkFriendsOnly.Margin = New-Object Windows.Forms.Padding(16, 5, 0, 0)
(New-Object Windows.Forms.ToolTip).SetToolTip($chkFriendsOnly, (L "Partidas en servers oficiales sin sala pública: casi siempre son de 'solo amigos' o privadas.`nSi entrás directo, el juego te mete igual en una partida de solo amigos."))
$chkMutation = New-Object Windows.Forms.CheckBox
$chkMutation.Text = (L "Incluir mutaciones"); $chkMutation.AutoSize = $true; $chkMutation.ForeColor = $C.Text
$chkMutation.Checked = [bool]$settings.IncludeMutations; $chkMutation.Margin = New-Object Windows.Forms.Padding(16, 5, 0, 0)
(New-Object Windows.Forms.ToolTip).SetToolTip($chkMutation, (L "Servers versus con mutaciones u otro modo (realismo, Taaannnkk!, etc.)."))
# Experimental: primero los servers "ideales" (poco ping y los lugares justos para el grupo, así se llena)
$chkIdeal = New-Object Windows.Forms.CheckBox
$chkIdeal.Text = (L "Primero los ideales"); $chkIdeal.AutoSize = $true; $chkIdeal.ForeColor = $C.Text
$chkIdeal.Checked = [bool]$settings.PreferIdeal; $chkIdeal.Margin = New-Object Windows.Forms.Padding(16, 5, 0, 0)
(New-Object Windows.Forms.ToolTip).SetToolTip($chkIdeal, "(Experimental) Ordena poniendo primero los que tienen poco ping y justo los lugares que necesitan`n(al entrar ustedes se llena la partida). Los 'seguros' siguen pesando: un 'depende' baja en la lista.")
$lblPing = New-FieldLabel (L "Ping máximo")
$lblPing.Margin = New-Object Windows.Forms.Padding(0, 6, 6, 0)

# Campaña y tipo de server (filtran la ultima busqueda al instante)
$btnCamp = New-FilterChip (L "Campañas") (L "Todas")
$btnCamp.AllValue = (L "Todas")
$menuCamp = New-Object Windows.Forms.ContextMenuStrip
$menuCamp.ShowCheckMargin = $true; $menuCamp.ShowImageMargin = $false
$itemAll = New-Object Windows.Forms.ToolStripMenuItem((L "Todas las campañas"))
[void]$menuCamp.Items.Add($itemAll)
[void]$menuCamp.Items.Add((New-Object Windows.Forms.ToolStripSeparator))
$savedCamps = @($settings.Campaigns | Where-Object { $_ })
$campItems = [ordered]@{}
foreach ($k in (@($campaigns.Keys) + 'custom')) {
    $label = if ($k -eq 'custom') { (L "Mapas custom / otros") } else { $campaigns[$k] }
    $it = New-Object Windows.Forms.ToolStripMenuItem($label)
    $it.CheckOnClick = $true; $it.Tag = $k; $it.Checked = $savedCamps -contains $k
    [void]$menuCamp.Items.Add($it)
    $campItems[$k] = $it
}
# Que el menu no se cierre en cada clic, asi se pueden tildar varias
$menuCamp.add_Closing({ if ($_.CloseReason -eq 'ItemClicked') { $_.Cancel = $true } })

# Dos filtros de casillas, iguales en las dos pestañas: Modo (que se juega) y Server (quien hostea).
# Sin nada tildado = todos. El estado vive en el Tag del boton (los eventos lo leen de $this).
function New-MultiPick($options, $saved, [string]$key) {
    $btn = New-FilterChip $key (L "Todos")
    $btn.AllValue = (L "Todos")
    $menu = New-Object Windows.Forms.ContextMenuStrip
    $menu.ShowCheckMargin = $true; $menu.ShowImageMargin = $false
    $all = New-Object Windows.Forms.ToolStripMenuItem((L "Todos"))
    [void]$menu.Items.Add($all)
    [void]$menu.Items.Add((New-Object Windows.Forms.ToolStripSeparator))
    $items = [ordered]@{}
    foreach ($k in $options.Keys) {
        $it = New-Object Windows.Forms.ToolStripMenuItem($options[$k])
        $it.CheckOnClick = $true; $it.Tag = $k; $it.Checked = @($saved) -contains $k
        [void]$menu.Items.Add($it)
        $items[$k] = $it
    }
    $menu.add_Closing({ if ($_.CloseReason -eq 'ItemClicked') { $_.Cancel = $true } })
    $pick = [pscustomobject]@{ Button = $btn; Menu = $menu; All = $all; Items = $items; Bulk = $false }
    $btn.Tag = $pick; $menu.Tag = $pick
    return $pick
}

$modeOptions = [ordered]@{ vanilla = 'Vanilla'; competitivo = (L "Competitivo"); zonemod = 'ZoneMod' }
$hostOptions = [ordered]@{ official = (L "Oficiales de Valve"); dedicated = (L "Dedicados"); listen = (L "Host local") }
# Config vieja (un solo combo "Tipo de server") -> los dos filtros nuevos
$savedMode = @($settings.ModeFilter | Where-Object { $_ })
$savedHost = @($settings.HostFilter | Where-Object { $_ })
if ($null -eq $settings.ModeFilter -and $null -eq $settings.HostFilter) {
    switch ([string]$settings.ServerType) {
        'Solo ZoneMod' { $savedMode = @('zonemod') }
        'Solo competitivos' { $savedMode = @('competitivo', 'zonemod') }
        'Sin competitivo (vanilla)' { $savedMode = @('vanilla') }
        'Solo oficiales de Valve' { $savedHost = @('official') }
        'Solo de la comunidad (dedicados)' { $savedHost = @('dedicated') }
        'Solo hosteadas por un jugador' { $savedHost = @('listen') }
        'Sin host local (oficial o dedicado)' { $savedHost = @('official', 'dedicated') }
    }
    if (-not $savedHost.Count -and [string]$settings.LobbyType -like 'Sin host local*') { $savedHost = @('official', 'dedicated') }
    if ($HideValve) { $savedHost = @('dedicated', 'listen') }
}
$pickMode = New-MultiPick $modeOptions $savedMode (L "Tipo")
$pickHost = New-MultiPick $hostOptions $savedHost 'Server'

# ---- Fila de filtros: "Filtros" (lo que casi no se toca) y un chip por cada filtro, con lo que tiene elegido ----
$chipBar = New-Object Windows.Forms.Panel
$chipBar.Dock = 'Top'; $chipBar.Height = 50; $chipBar.BackColor = $C.Panel
$chipBar.Padding = New-Object Windows.Forms.Padding(16, 9, 16, 0)
$chipFlow = New-Object Windows.Forms.FlowLayoutPanel
$chipFlow.Dock = 'Fill'; $chipFlow.WrapContents = $false; $chipFlow.BackColor = $C.Panel
$chipRight = New-Object Windows.Forms.FlowLayoutPanel
$chipRight.Dock = 'Right'; $chipRight.AutoSize = $true; $chipRight.WrapContents = $false; $chipRight.BackColor = $C.Panel

$btnFilters = New-FilterChip '' (Get-UiText (L "Filtros"))
$btnFilters.Chevron = $false; $btnFilters.Fill = $C.CardHi; $btnFilters.FillActive = $C.Text; $btnFilters.ValueActive = $C.Bg
$btnFilters.Glyph = [string][char]0x2630; $btnFilters.GlyphFont = New-Object Drawing.Font('Segoe UI Symbol', 10)
$btnFilters.Fit()
$chipGame = New-FilterChip (L "Modo") 'Versus'
$chipGame.add_Click({ Show-ChipMenu $chipGame $menuGame })
Update-GameButton
$chipPing = New-FilterChip (L "Ping máx.") ''
$chipSort = New-FilterChip (L "Ordenar") ''
$chipSort.Fill = [Drawing.Color]::Empty; $chipSort.Border = [Drawing.Color]::Empty; $chipSort.Margin = New-Object Windows.Forms.Padding(0)
$chipFlow.Controls.AddRange(@($btnFilters, $chipGame, $chipPing, $pickMode.Button, $pickHost.Button, $btnCamp))
$chipRight.Controls.Add($chipSort)
$chipBar.Controls.Add($chipRight)
$chipBar.Controls.Add($chipFlow)
$chipFlow.BringToFront()
$tips.SetToolTip($chipGame, (L "Modo de juego a buscar: versus, versus realista, versus supervivencia o búsqueda (scavenge)"))
$tips.SetToolTip($pickMode.Button, (L "Qué se juega en el server: vanilla, competitivo (confogl) o ZoneMod"))
$tips.SetToolTip($pickHost.Button, (L "Quién hostea: oficiales de Valve, servers dedicados de la comunidad o un jugador"))
# Si la ventana es angosta, los chips muestran solo el valor ("Versus" en vez de "Modo Versus")
# Si no entra, se esconden las claves de a una (de derecha a izquierda); si ni así entra, la fila pasa a dos líneas.
function Update-ChipLayout {
    if (-not $chipBar.IsHandleCreated -and $chipBar.ClientSize.Width -lt 100) { return }
    $order = @($chipSort, $btnCamp, $pickHost.Button, $pickMode.Button, $chipPing, $chipGame)
    foreach ($ch in $order + $btnFilters) { $ch.Compact = $false; $ch.PadX = 12; $ch.Fit() }
    $avail = $chipBar.ClientSize.Width - $chipBar.Padding.Horizontal
    $fits = {
        $need = 0; foreach ($ch in @($chipFlow.Controls)) { if ($ch.Visible) { $need += $ch.Width + $ch.Margin.Right } }
        return ($need + $chipSort.Width + 8) -le $avail
    }
    $ok = & $fits
    foreach ($ch in $order) { if ($ok) { break }; $ch.Compact = $true; $ch.Fit(); $ok = & $fits }
    # Último intento antes de partir la fila: chips más ajustados
    if (-not $ok) { foreach ($ch in $order + $btnFilters) { $ch.PadX = 9; $ch.Fit() }; $ok = & $fits }
    $chipFlow.WrapContents = -not $ok
    $chipFlow.PerformLayout()
    $wrapped = @($chipFlow.Controls | Where-Object { $_.Visible -and $_.Top -gt 10 }).Count -gt 0
    $chipBar.Height = if ($wrapped) { 90 } else { 50 }
}
$chipBar.add_Resize({ Update-ChipLayout })

# Ping máximo: valores rápidos o uno escrito a mano. Cambiarlo vuelve a buscar (el ping se mide al buscar).
$menuPing = New-Object Windows.Forms.ContextMenuStrip
$menuPing.ShowCheckMargin = $true; $menuPing.ShowImageMargin = $false
$pingItems = @{}
foreach ($pv in 60, 100, 150, 200, 400) {
    $pi = New-Object Windows.Forms.ToolStripMenuItem($(if ($pv -ge 400) { (L "Sin límite") } else { ((L "{0} ms") -f $pv) }))
    $pi.Tag = $pv
    $pi.add_Click({ Set-MaxPing ([int]$this.Tag) })
    [void]$menuPing.Items.Add($pi)
    $pingItems[$pv] = $pi
}
[void]$menuPing.Items.Add((New-Object Windows.Forms.ToolStripSeparator))
$pingLabel = New-Object Windows.Forms.ToolStripLabel((L "Otro (20 a 400 ms), y Enter:"))
$pingLabel.ForeColor = $C.Dim
$pingBox = New-Object Windows.Forms.ToolStripTextBox
$pingBox.BackColor = $C.Input; $pingBox.ForeColor = $C.Text; $pingBox.BorderStyle = 'FixedSingle'; $pingBox.Width = 70
$pingBox.MaxLength = 3
$pingBox.add_KeyDown({
        if ($_.KeyCode -ne 'Enter') { return }
        $_.SuppressKeyPress = $true
        $v = 0
        if ([int]::TryParse(($pingBox.Text -replace '[^0-9]'), [ref]$v) -and $v -gt 0) { $menuPing.Close(); Set-MaxPing ([math]::Min(400, [math]::Max(20, $v))) }
    })
[void]$menuPing.Items.AddRange([Windows.Forms.ToolStripItem[]]@($pingLabel, $pingBox))
# El campo no toma el foco al abrir: con el foco adentro, el menú deja de resaltar las opciones al pasar el mouse
$menuPing.add_Opened({ $pingBox.Text = [string][int]$numPing.Value })
$pingBox.add_Enter({ $pingBox.SelectAll() })
function Update-PingChip {
    $v = [int]$numPing.Value
    $chipPing.Value = if ($v -ge 400) { (L "Sin límite") } else { ((L "{0} ms") -f $v) }
    $chipPing.Fit()
    foreach ($k in $pingItems.Keys) { $pingItems[$k].Checked = $k -eq $v }
}
function Set-MaxPing([int]$v) {
    if ($v -eq [int]$numPing.Value) { return }
    $numPing.Value = $v
    Update-PingChip; Update-ChipLayout
    Write-AppLog "Ping máximo: $v"
    if ($btnSearch.Enabled -and $script:view -eq 'servers') { $btnSearch.PerformClick() }
}
$chipPing.add_Click({ Show-ChipMenu $chipPing $menuPing })
Update-PingChip

# Ordenar: más seguros (lo de siempre), ideales, menor ping o más lugares libres.
# "Ideales" sigue atado a $chkIdeal (de eso depende el cartel "JUSTO PARA USTEDES").
$script:sortMode = if ($settings.SortMode -in 'safe', 'ideal', 'ping', 'free') { [string]$settings.SortMode } elseif ($chkIdeal.Checked) { 'ideal' } else { 'safe' }
$chkIdeal.Checked = $script:sortMode -eq 'ideal'
$sortNames = [ordered]@{ safe = (L "Más seguros primero"); ideal = (L "Ideales primero"); ping = (L "Menor ping"); free = (L "Más lugares libres") }
$sortShort = @{ safe = (L "Más seguros"); ideal = (L "Ideales primero"); ping = (L "Menor ping"); free = (L "Más lugares") }
$sortTips = @{
    safe  = (L "Primero donde seguro quedan en el mismo equipo, después por ping.")
    ideal = (L "(Experimental) Primero los de poco ping y justo los lugares que necesitan (al entrar ustedes se llena la partida).`nLos 'seguros' siguen pesando.")
    ping  = (L "Del ping más bajo al más alto, sin mirar nada más.")
    free  = (L "Primero los que tienen más lugares libres (después, por ping).")
}
$menuSort = New-Object Windows.Forms.ContextMenuStrip
$menuSort.ShowCheckMargin = $true; $menuSort.ShowImageMargin = $false
$sortItems = @{}
foreach ($k in $sortNames.Keys) {
    $it = New-Object Windows.Forms.ToolStripMenuItem($sortNames[$k])
    $it.Tag = $k; $it.ToolTipText = $sortTips[$k]
    $it.add_Click({ Set-SortMode ([string]$this.Tag) })
    [void]$menuSort.Items.Add($it)
    $sortItems[$k] = $it
}
function Get-SortedRows($rows) {
    switch ($script:sortMode) {
        'ideal' { return @(Get-IdealOrder $rows ([int]$numParty.Value)) }
        'ping' { return @($rows | Sort-Object { if ($null -eq $_.Ping) { 9999 } else { [int]$_.Ping } }) }
        'free' { return @($rows | Sort-Object { - ([int]$_.Max - [int]$_.Humans) }, { if ($null -eq $_.Ping) { 9999 } else { [int]$_.Ping } }) }
        default { return @(Sort-ServerRows $rows) }
    }
}
function Set-SortMode([string]$m) {
    if ($m -eq $script:sortMode) { return }
    $script:sortMode = $m
    Update-SortChip
    Write-AppLog "Orden: $m"
    $want = $m -eq 'ideal'
    if ($chkIdeal.Checked -ne $want) { $chkIdeal.Checked = $want }   # eso ya redibuja la lista
    else { Show-Rows }
}
function Update-SortChip {
    $chipSort.Value = $sortShort[$script:sortMode]
    $chipSort.Fit()
    foreach ($k in $sortItems.Keys) { $sortItems[$k].Checked = $k -eq $script:sortMode }
}
$chipSort.add_Click({ Show-ChipMenu $chipSort $menuSort })
Update-SortChip

# ---- Panel "Filtros": interruptores para lo que casi no se cambia ----
$filterPanel = New-Object Windows.Forms.FlowLayoutPanel
$filterPanel.Dock = 'Top'; $filterPanel.Height = 74; $filterPanel.BackColor = RGB 23 22 21
$filterPanel.Padding = New-Object Windows.Forms.Padding(16, 10, 16, 0); $filterPanel.WrapContents = $false
$filterPanel.Visible = $false
$script:filtersOpen = $false
function New-SwitchOption([string]$label, [string]$desc, $chk, [scriptblock]$after) {
    $tile = New-Object L4dToggleTile
    $tile.Title = $label; $tile.Desc = $desc; $tile.TitleFont = $F.Body; $tile.DescFont = $F.Small
    $tile.On = $chk.Checked
    $tile.Fill = $C.Card; $tile.Hover = $C.CardHi; $tile.FillOn = RGB 58 21 21; $tile.Line = RGB 66 62 57
    $tile.Accent = $C.Accent; $tile.Box = RGB 107 101 93; $tile.TextColor = $C.Text; $tile.DimColor = $C.Dim
    $tile.Margin = New-Object Windows.Forms.Padding(0, 0, 10, 0)
    $tile.Fit()
    $tile.Tag = @{ Chk = $chk; After = $after }
    $tile.add_Toggled({ $this.Tag.Chk.Checked = $this.On; Update-FiltersChip; if ($this.Tag.After) { & $this.Tag.After } })
    return $tile
}
$optBig = New-SwitchOption (L "Servers de más de 8") (L "Partidas 5v5 o más grandes") $chkBig { if ($btnSearch.Enabled) { $btnSearch.PerformClick() } }
$optFriends = New-SwitchOption (L "Servers solo de amigos") (L "Oficiales sin sala pública") $chkFriendsOnly $null
$optMutation = New-SwitchOption (L "Mutaciones") (L "Realismo, Taaannnkk! y otros") $chkMutation $null
$filterPanel.Controls.AddRange(@($optBig, $optFriends, $optMutation))
$tips.SetToolTip($optBig, (L "Partidas de 5 contra 5 o más grandes. Cambiarlo vuelve a buscar."))
$tips.SetToolTip($optFriends, (L "Partidas en servers oficiales sin sala pública: casi siempre son de 'solo amigos' o privadas.`nSi entrás directo, el juego te mete igual en una partida de solo amigos."))
$tips.SetToolTip($optMutation, (L "Servers versus con mutaciones u otro modo (realismo, Taaannnkk!, etc.)."))
# Los tres recuadros se reparten el ancho
function Update-FilterTiles {
    $w = [int][math]::Floor(($filterPanel.ClientSize.Width - $filterPanel.Padding.Horizontal - 20) / 3)
    if ($w -lt 80) { return }
    foreach ($o in $optBig, $optFriends, $optMutation) { $o.Width = $w }
    $optMutation.Margin = New-Object Windows.Forms.Padding(0)
}
$filterPanel.add_Resize({ Update-FilterTiles })
$filterPanel.add_VisibleChanged({ if ($filterPanel.Visible) { Update-FilterTiles } })
function Update-FiltersChip {
    $n = @($chkBig, $chkFriendsOnly, $chkMutation | Where-Object { $_.Checked }).Count
    $btnFilters.Value = Get-UiText $(if ($n) { ((L "Filtros ({0})") -f $n) } else { (L "Filtros") })
    $btnFilters.Active = $script:filtersOpen
    $btnFilters.Fit()
}
$btnFilters.add_Click({
        $script:filtersOpen = -not $script:filtersOpen
        $filterPanel.Visible = $script:filtersOpen -and $script:view -eq 'servers'
        Update-FiltersChip
    })
$tips.SetToolTip($btnFilters, (L "Más opciones: servers grandes, solo amigos y mutaciones"))
Update-FiltersChip
if ($Screenshot -and $env:L4D2_SHOT_FILTERS) { $script:filtersOpen = $true; $filterPanel.Visible = $true; Update-FiltersChip }   # pruebas: captura con el panel abierto


# Opciones viejas que ya no se muestran (se guardan igual en la config)
$chkShare = New-Object Windows.Forms.CheckBox
$chkShare.Checked = [bool]$settings.Share
$btnKey = New-FlatButton 'API key' $C.CardHi (RGB 74 70 65) 190 26

# ---- Tu grupo (como en los juegos de hoy): un líder y los que lo siguen ----
# Te unís al grupo de un amigo desde "Unirse a un amigo" y la app te lleva a donde vaya el líder.
$groupBar = New-Object Windows.Forms.Panel
$groupBar.Dock = 'Top'; $groupBar.Height = 54; $groupBar.BackColor = $C.Bg
$groupBar.Padding = New-Object Windows.Forms.Padding(16, 10, 16, 8)
$groupLeft = New-Object Windows.Forms.FlowLayoutPanel
$groupLeft.Dock = 'Fill'; $groupLeft.WrapContents = $false; $groupLeft.BackColor = $C.Bg
$groupRight = New-Object Windows.Forms.FlowLayoutPanel
$groupRight.Dock = 'Right'; $groupRight.AutoSize = $true; $groupRight.WrapContents = $false; $groupRight.BackColor = $C.Bg
$groupMembers = New-Object Windows.Forms.FlowLayoutPanel
$groupMembers.AutoSize = $true; $groupMembers.WrapContents = $false; $groupMembers.BackColor = $C.Bg
$groupMembers.Margin = New-Object Windows.Forms.Padding(0)
$groupHint = New-Text '' $F.Small $C.Dim
$groupHint.Margin = New-Object Windows.Forms.Padding(10, 9, 0, 0)
$lblGroup = New-Text (Get-UiText (L "Tu grupo")) $F.H $C.Text
$lblGroup.Margin = New-Object Windows.Forms.Padding(0, 4, 12, 0)
$groupLeft.Controls.AddRange(@($lblGroup, $groupMembers, $groupHint))

$btnJoinFriend = New-FlatButton (Get-UiText (L "Unirse a un amigo  ▾")) $C.Accent $C.AccentHi 190 32
$btnJoinFriend.Margin = New-Object Windows.Forms.Padding(8, 0, 0, 0)
$tips.SetToolTip($btnJoinFriend, (L "Elegí un amigo y entrás a su grupo: la app te lleva a su server o sala cada vez que se mueve."))
$menuFriends = New-Object Windows.Forms.ContextMenuStrip
$menuFriends.ShowImageMargin = $true; $menuFriends.ImageScalingSize = New-Object Drawing.Size(24, 24)
$btnPause = New-FlatButton (Get-UiText (L "Pausar")) $C.CardHi (RGB 74 70 65) 120 32
$btnPause.Font = $F.Chip; $btnPause.Margin = New-Object Windows.Forms.Padding(8, 0, 0, 0); $btnPause.Visible = $false
$btnLeave = New-FlatButton (Get-UiText (L "Salir")) $C.CardHi (RGB 74 70 65) 80 32
$btnLeave.Font = $F.Chip; $btnLeave.Margin = New-Object Windows.Forms.Padding(8, 0, 0, 0); $btnLeave.Visible = $false
$groupRight.Controls.AddRange(@($btnPause, $btnLeave, $btnJoinFriend))
$groupBar.Controls.Add($groupRight)
$groupBar.Controls.Add($groupLeft)
$groupLeft.BringToFront()   # el Fill se acomoda despues del de la derecha

# Dónde están los del grupo (se llena con el vigía de Steam; ver "dónde están" más abajo)
$wherePanel = New-Object Windows.Forms.Panel
$wherePanel.Dock = 'Top'; $wherePanel.Height = 0; $wherePanel.BackColor = $C.Panel; $wherePanel.Visible = $false

# Lista de tarjetas
$list = New-Object Windows.Forms.FlowLayoutPanel
$list.Dock = 'Fill'; $list.AutoScroll = $true; $list.FlowDirection = 'TopDown'; $list.WrapContents = $false
$list.BackColor = $C.Bg; $list.Padding = New-Object Windows.Forms.Padding(16, 14, 16, 8)
$list.GetType().GetProperty('DoubleBuffered', [Reflection.BindingFlags]'NonPublic, Instance').SetValue($list, $true, $null)

# Barra de estado
$statusBar = New-Object Windows.Forms.Panel
$statusBar.Dock = 'Bottom'; $statusBar.Height = 30; $statusBar.BackColor = $C.Panel
$status = New-Text (L "Elegí cuántos son y tocá Buscar.") $F.Small $C.Dim
$status.Location = New-Object Drawing.Point(16, 7)
$statusBar.Controls.Add($status)
$btnRestart = New-FlatButton (L "Reiniciar") $C.Accent $C.AccentHi 220 24
$btnRestart.Font = $F.Small; $btnRestart.Visible = $false
$btnRestart.Margin = New-Object Windows.Forms.Padding(0, 3, 10, 0)
# Derecha de la barra: [Reiniciar (si hay versión nueva)] [♥ Apoyar] [vN]
$statusRight = New-Object Windows.Forms.FlowLayoutPanel
$statusRight.Dock = 'Right'; $statusRight.AutoSize = $true; $statusRight.WrapContents = $false
$statusRight.BackColor = $C.Panel; $statusRight.Padding = New-Object Windows.Forms.Padding(0, 0, 12, 0)
$btnSupport = New-Object L4dPill
$btnSupport.Value = (L "♥  Apoyar"); $btnSupport.ValueFont = $F.Small; $btnSupport.Chevron = $false; $btnSupport.PadX = 10
$btnSupport.ValueColor = $C.Orange; $btnSupport.Fill = $C.Panel; $btnSupport.Hover = $C.Card; $btnSupport.FillActive = $C.Card
$btnSupport.Border = RGB 107 58 22; $btnSupport.BorderActive = $C.Orange
$btnSupport.BackColor = $C.Panel; $btnSupport.Height = 22; $btnSupport.Cursor = 'Hand'
$btnSupport.Margin = New-Object Windows.Forms.Padding(0, 4, 10, 0)
$btnSupport.Fit()
$tips.SetToolTip($btnSupport, (L "La app es y va a seguir siendo gratis. Si te sirve, podés invitarme un café."))
$btnSupport.add_Click({ Show-ChipMenu $btnSupport $menuSupport -Up })
$btnReport = New-Object L4dPill
$btnReport.Value = (L "Reportar un problema"); $btnReport.ValueFont = $F.Small; $btnReport.Chevron = $false; $btnReport.PadX = 10
$btnReport.ValueColor = $C.Dim; $btnReport.Fill = $C.Panel; $btnReport.Hover = $C.Card; $btnReport.FillActive = $C.Card
$btnReport.Border = RGB 62 60 56; $btnReport.BorderActive = $C.Dim
$btnReport.BackColor = $C.Panel; $btnReport.Height = 22; $btnReport.Cursor = 'Hand'
$btnReport.Margin = New-Object Windows.Forms.Padding(0, 4, 8, 0)
$btnReport.Fit()
$tips.SetToolTip($btnReport, (L "¿Encontraste un error o te falta algo? Contámelo y me llega directo."))
$btnReport.add_Click({ Show-ReportDialog })
$lblVer = New-Text "v$AppVersion" $F.Small $C.Dim
$lblVer.Margin = New-Object Windows.Forms.Padding(0, 7, 0, 0)
$statusRight.Controls.AddRange(@($btnRestart, $btnReport, $btnSupport, $lblVer))
$statusBar.Controls.Add($statusRight)
$statusRight.BringToFront()

$form.Controls.Add($list)
$form.Controls.Add($statusBar)
$form.Controls.Add($wherePanel)
$form.Controls.Add($groupBar)
$form.Controls.Add($filterPanel)
$form.Controls.Add($chipBar)
$form.Controls.Add($header)

# ---------------- tarjetas ----------------
function Get-CardWidth { return [math]::Max(600, $list.Width - [Windows.Forms.SystemInformation]::VerticalScrollBarWidth - $list.Padding.Horizontal - 4) }   # haya barra o no, el mismo ancho

function Get-PingColor([int]$ms) {
    if ($ms -le 60) { return $C.Green }
    if ($ms -le 100) { return $C.Amber }
    return $C.Orange
}

# Imagen del mapa recortada al tamaño de la tarjeta, que se funde con el fondo a la derecha
$script:thumbCache = @{}
function Get-CardThumb($img, [int]$w, [int]$h, $bg = $C.Card) {
    $key = "$([Runtime.CompilerServices.RuntimeHelpers]::GetHashCode($img))_$($w)x$($h)_$($bg.ToArgb())"
    if ($script:thumbCache.ContainsKey($key)) { return $script:thumbCache[$key] }
    $bmp = New-Object Drawing.Bitmap($w, $h)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.Clear([Drawing.Color]::Black)
    $s = [math]::Max($w / $img.Width, $h / $img.Height)   # cubrir y recortar el sobrante
    $dw = $img.Width * $s; $dh = $img.Height * $s
    $g.DrawImage($img, [single](($w - $dw) / 2), [single](($h - $dh) / 2), [single]$dw, [single]$dh)
    $fadeW = 70
    $fade = New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Rectangle(($w - $fadeW), 0, $fadeW, $h)), ([Drawing.Color]::FromArgb(0, $bg)), $bg, 0.0)
    $g.FillRectangle($fade, ($w - $fadeW), 0, $fadeW, $h)
    $g.Dispose()
    $script:thumbCache[$key] = $bmp
    return $bmp
}

# Una marca por lugar: llenas = jugadores, vacias = lugares libres (servers de mas de 8: solo el numero)
$script:pipCache = @{}
function Get-SlotPips([int]$humans, [int]$max, $color, $bg = $C.Card) {
    $key = "$humans/$max/$($color.ToArgb())/$($bg.ToArgb())"
    if ($script:pipCache.ContainsKey($key)) { return $script:pipCache[$key] }
    $bmp = New-Object Drawing.Bitmap(120, 12)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.Clear($bg)
    if ($max -ge 1 -and $max -le 8) {
        $pw = 11; $gap = 3   # sin separar equipos: no sabemos como estan repartidos
        $total = $max * $pw + ($max - 1) * $gap
        $x = [int]((120 - $total) / 2)
        $full = New-Object Drawing.SolidBrush($C.Text)
        $empty = New-Object Drawing.Pen($color, 2)
        for ($i = 0; $i -lt $max; $i++) {
            if ($i -lt $humans) { $g.FillRectangle($full, $x, 1, $pw, 10) }
            else { $g.DrawRectangle($empty, ($x + 1), 2, ($pw - 2), 8) }
            $x += $pw + $gap
        }
    }
    $g.Dispose()
    $script:pipCache[$key] = $bmp
    return $bmp
}

function New-Card($r) {
    $W = Get-CardWidth; $H = 120
    $statusColor = switch ($r.Estado) { 'Seguro' { $C.Green } 'Probable' { $C.Amber } default { $C.Gray } }

    $card = New-Object L4dCard
    $card.Size = New-Object Drawing.Size($W, $H); $card.BackColor = $C.Card
    $card.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 10)

    $strip = New-Object Windows.Forms.Panel
    $strip.BackColor = $statusColor; $strip.Location = New-Object Drawing.Point(0, 0); $strip.Size = New-Object Drawing.Size(4, $H)

    $pic = New-Object Windows.Forms.PictureBox
    # Con la ventana angosta la imagen se achica, así el nombre del mapa entra entero
    $picW = if ($W -lt 820) { 140 } else { 240 }
    $pic.Location = New-Object Drawing.Point(4, 0); $pic.Size = New-Object Drawing.Size($picW, $H)
    $pic.SizeMode = 'Normal'; $pic.BackColor = $C.Card
    $img = $null
    if ($r.Campaign -eq 'custom') {
        $id = if ($r.WorkshopId) { $r.WorkshopId } else { Get-CustomWorkshopId $script:customIx $r.Mapa }
        if ($id) { $img = Get-MapImage "ws_$id" }
        if (-not $img) { $img = Get-MapImage $r.Mapa }
        if (-not $img) { $img = Get-MapImage 'addon' }   # imagen generica de "addon" del juego, mejor que negro
    } else { $img = Get-MapImage $r.Mapa }
    if ($img) { $pic.Image = Get-CardThumb $img $picW $H }
    else {
        $noimg = New-Text $r.Mapa $F.Small $C.Dim
        $noimg.AutoSize = $false; $noimg.Dock = 'Fill'; $noimg.TextAlign = 'MiddleCenter'
        $pic.Controls.Add($noimg)
    }

    $x = $picW + 22; $rightW = 320   # botones + contador de lugares
    $isLobby = $r.Kind -eq 'lobby'
    $link = if ($r.Link) { $r.Link } else { "steam://connect/$($r.Addr)" }
    # Mapa custom: buscar su campaña de la Workshop (imagen y nombre)
    $wsId = ''; $titleText = if ($r.Title) { Convert-FinderText $r.Title } else { Get-MapTitle $r.Mapa }
    if ($r.Campaign -eq 'custom') {
        $wsId = if ($r.WorkshopId) { $r.WorkshopId } else { Get-CustomWorkshopId $script:customIx $r.Mapa }
        if ($wsId) {
            if (-not [IO.File]::Exists((Join-Path $mapDir "ws_$wsId.jpg")) -and -not $script:wsTried[$wsId]) { $script:wsPending[$wsId] = $true }
            if (-not $isLobby -and $script:customIx.Titles[$wsId]) { $titleText = "$($script:customIx.Titles[$wsId])  ·  $($r.Mapa)" }
        }
    }
    $t = New-Text (Get-UiText $titleText) $F.H $C.Text
    $t.Location = New-Object Drawing.Point($x, 12)

    $name = New-Text $r.Nombre $F.Body $C.Dim
    $name.AutoSize = $false; $name.AutoEllipsis = $true
    $name.Location = New-Object Drawing.Point($x, 42); $name.Size = New-Object Drawing.Size(($W - $x - $rightW - 10), 20)
    $name.Anchor = 'Top, Left, Right'

    $chips = New-Object Windows.Forms.FlowLayoutPanel
    $chips.BackColor = [Drawing.Color]::Transparent; $chips.WrapContents = $false
    $chips.Location = New-Object Drawing.Point($x, 68); $chips.Size = New-Object Drawing.Size(($W - $x - $rightW - 10), 22)
    $chips.Anchor = 'Top, Left, Right'
    $isMarked = $r.Kind -ne 'lobby' -and $script:marked.Contains([string]$r.Addr)
    if ($isMarked) { $chips.Controls.Add((New-Chip (L "MARCADO") $C.Text $C.Bg)) }
    if ($r.Kind -ne 'lobby' -and $script:favs.Contains([string]$r.Addr)) { $chips.Controls.Add((New-Chip (L "FAVORITO") $C.Amber $C.Bg)) }
    $chips.Controls.Add((New-Chip (L $r.Estado).ToUpper() $statusColor $C.Bg))

    if ($chkIdeal.Checked -and ([int]$r.Max - [int]$r.Humans) -eq [math]::Max(1, [int]$numParty.Value)) { $chips.Controls.Add((New-Chip (L "JUSTO PARA USTEDES") $C.Green $C.Bg)) }
    if ($r.Config) { $chips.Controls.Add((New-Chip $r.Config.ToUpper() $C.Blue $C.Bg)) }
    elseif ($r.Competitive) { $chips.Controls.Add((New-Chip (L "COMPETITIVO") $C.Blue $C.Bg)) }
    if ($r.Premade) { $chips.Controls.Add((New-Chip ((L "GRUPO ARMADO ({0})") -f $($r.Premade)) $C.CardHi $C.Orange)) }
    # Estuviste en este server hace poco (para no volver a entrar sin darte cuenta)
    if ($r.Kind -ne 'lobby') {
        $ago = Get-RecentAgo $r.Addr
        if ($ago) { $chips.Controls.Add((New-Chip $ago.Text $C.CardHi $(if ($ago.Minutes -lt 30) { $C.Orange } else { $C.Dim }))) }
    }
    if ($r.Idle) { $chips.Controls.Add((New-Chip (L "SIN PARTIDA (ESPERAN GENTE)") $C.CardHi $C.Orange)) }
    if ($isLobby) { $chips.Controls.Add((New-Chip (L "SALA DE ESPERA") $C.Blue $C.Bg)) }
    if ($isLobby -and $r.Server -eq 'listen') { $chips.Controls.Add((New-Chip (L "HOST LOCAL") $C.CardHi $C.Amber)) }
    if ($r.Custom -or (-not $isLobby -and $r.Campaign -eq 'custom')) { $chips.Controls.Add((New-Chip (L "MAPA CUSTOM") $C.CardHi $C.Amber)) }
    if ($r.Valve -and -not $isLobby) { $chips.Controls.Add((New-Chip (L "OFICIAL VALVE") $C.CardHi $C.Dim)) }
    if ($r.FriendsOnly) { $chips.Controls.Add((New-Chip (L "SOLO AMIGOS?") $C.CardHi $C.Orange)) }
    if ($r.Mutation) { $chips.Controls.Add((New-Chip (L "MUTACIÓN") $C.CardHi $C.Amber)) }
    if ($r.Max -gt 8) { $chips.Controls.Add((New-Chip ((L "GRANDE ({0})") -f $($r.Max)) $C.CardHi $C.Amber)) }

    # La explicacion solo cuando dice algo que el contador no dice (cómo estarian repartidos)
    $hintText = if ($r.Estado -ne 'Seguro') { Convert-FinderText $r.Hint } else { '' }
    $hint = New-Text $hintText $F.Small $C.Dim
    $hint.AutoSize = $false; $hint.AutoEllipsis = $true
    $hint.Location = New-Object Drawing.Point($x, 94); $hint.Size = New-Object Drawing.Size(($W - $x - $rightW - 10), 20)
    $hint.Anchor = 'Top, Left, Right'

    # Contador de lugares, grande para leerlo de un vistazo: "6/8", una marca por lugar y cuántos quedan
    $free = [math]::Max(0, [int]$r.Max - [int]$r.Humans)
    $party = [math]::Max(1, [int]$numParty.Value)
    $freeColor = if ($free -ge $party -and $r.Estado -eq 'Seguro') { $C.Green } elseif ($free -ge $party) { $C.Amber } else { $C.Orange }
    $slotX = $W - 176 - 132
    $slots = New-Text "$($r.Humans)/$($r.Max)" $F.Slots $C.Text
    $slots.AutoSize = $false; $slots.TextAlign = 'MiddleCenter'
    $slots.Size = New-Object Drawing.Size(120, 46); $slots.Location = New-Object Drawing.Point($slotX, 12); $slots.Anchor = 'Top, Right'
    $pips = New-Object Windows.Forms.PictureBox
    $pips.Size = New-Object Drawing.Size(120, 12); $pips.Location = New-Object Drawing.Point($slotX, 62); $pips.Anchor = 'Top, Right'
    $pips.BackColor = $C.Card; $pips.Image = Get-SlotPips ([int]$r.Humans) ([int]$r.Max) $freeColor
    $freeText = switch ($free) { 0 { (L "Lleno") } 1 { (L "Queda 1") } default { ((L "Quedan {0}") -f $free) } }
    $slotsSub = New-Text (Get-UiText $freeText) $F.SlotsSub $freeColor
    $slotsSub.AutoSize = $false; $slotsSub.TextAlign = 'MiddleCenter'
    $slotsSub.Size = New-Object Drawing.Size(120, 20); $slotsSub.Location = New-Object Drawing.Point($slotX, 80); $slotsSub.Anchor = 'Top, Right'

    # Los lobbies no tienen ping: Steam solo dice si estan en tu region o lejos
    $ping = if (-not $isLobby) { New-Text "$($r.Ping) ms" $F.Ping (Get-PingColor $r.Ping) }
    elseif ($r.Near) { New-Text (L "Tu región") $F.Btn $C.Green }
    else { New-Text (L "Otra región") $F.Btn $C.Orange }
    $ping.AutoSize = $false; $ping.TextAlign = 'MiddleRight'
    $ping.Size = New-Object Drawing.Size(160, 26); $ping.Location = New-Object Drawing.Point(($W - 176), 8)
    $ping.Anchor = 'Top, Right'

    $join = New-FlatButton (Get-UiText (L "Unirme")) $C.Accent $C.AccentHi 160 34
    $join.Location = New-Object Drawing.Point(($W - 176), 40); $join.Anchor = 'Top, Right'; $join.Tag = $link
    $join.add_Click({ Invoke-Join $this.Tag })

    $copy = New-FlatButton (Get-UiText (L "Copiar link")) $C.CardHi (RGB 74 70 65) 160 28
    $copy.Font = $F.Chip
    $copy.Location = New-Object Drawing.Point(($W - 176), 80); $copy.Anchor = 'Top, Right'; $copy.Tag = $link
    $copy.add_Click({ Copy-Link $this.Tag })
    # Oficial de Valve todavía sin verificar (búsqueda en curso): sin botones hasta saber si su partida es
    # pública. Si resulta de solo amigos o de un server falso, la tarjeta se va (salvo que esté marcada).
    if ($r.Pending) {
        foreach ($btn in $join, $copy) { $btn.Enabled = $false; $btn.BackColor = $C.CardHi; $btn.ForeColor = $C.Dim }
        $join.Text = Get-UiText (L "Verificando...")
        $tips.SetToolTip($join, (L "Revisando si esta partida oficial es pública (no de solo amigos). Tarda unos segundos. Tocá la tarjeta para marcarla y no perderla de vista."))
    }

    # Clic en la tarjeta (fuera de los botones): marcarla. Queda arriba de todo y sigue ahí cuando la lista
    # se actualiza o se vuelve a buscar (mientras la app esté abierta).
    $card.Tag = $r
    if (-not $isLobby) {
        $card.Cursor = 'Hand'
        $card.add_MouseClick({
                param($s, $e)
                if ($e.Button -eq 'Left') { Request-Mark ([string]$s.Tag.Addr) }
                elseif ($e.Button -eq 'Right') { Show-CardMenu $s $e.Location }
            })
        $tips.SetToolTip($card, ((L $(if ($isMarked) { 'Marcado. Clic para desmarcarlo.' } else { 'Clic para marcarlo: queda arriba de la lista y no se pierde cuando se actualiza.' })) + '  ' + (L 'Clic derecho: favoritos.')))
    }

    $card.Controls.AddRange(@($strip, $pic, $t, $name, $chips, $hint, $slots, $pips, $slotsSub, $ping, $join, $copy))
    $frame = if ($isMarked) { { param($g, $w, $h) $pen = New-Object Drawing.Pen($C.Text, 2); $g.DrawRectangle($pen, 1, 1, $w - 2, $h - 2); $pen.Dispose() } } else { $null }
    Convert-CardToImage $card @($join, $copy) $frame
    return $card
}

# ---------------- servers marcados ----------------
# Direcciones (ip:puerto) marcadas con un clic. Duran mientras la app esté abierta.
$script:marked = New-Object 'System.Collections.Generic.HashSet[string]'
function Test-Marked($r) { return $r.Kind -ne 'lobby' -and $script:marked.Contains([string]$r.Addr) }
function Test-Fav($r) { return $r.Kind -ne 'lobby' -and $script:favs.Contains([string]$r.Addr) }
# Los marcados primero, después los favoritos y después el resto (cada grupo en el orden que ya tenía)
function Select-MarkedFirst($rows) {
    return @(@($rows | Where-Object { Test-Marked $_ }) + @($rows | Where-Object { -not (Test-Marked $_) -and (Test-Fav $_) }) +
        @($rows | Where-Object { -not (Test-Marked $_) -and -not (Test-Fav $_) }))
}

# ---------------- favoritos ----------------
# Servers guardados (clic derecho en la tarjeta). Quedan en settings.json: addr + nombre (para reconocerlos).
# Cada búsqueda los mide siempre, aunque Steam no los liste y aunque tengan más ping del máximo.
# Los oficiales de Valve no: cada partida cae en un puerto distinto, guardarlos no sirve para volver.
$script:favs = New-Object 'System.Collections.Generic.HashSet[string]'
$script:favNames = @{}
foreach ($fv in @($settings.Favorites)) { if ($fv -and $fv.Addr) { [void]$script:favs.Add([string]$fv.Addr); $script:favNames[[string]$fv.Addr] = [string]$fv.Name } }
# Prueba: L4D2_FAKE_FAV=ip:puerto,... (solo con -Screenshot) carga favoritos sin tocar settings.json
if ($Screenshot -and $env:L4D2_FAKE_FAV) { foreach ($fa in ($env:L4D2_FAKE_FAV -split ',')) { if ($fa) { [void]$script:favs.Add($fa); $script:favNames[$fa] = "prueba $fa" } } }
function Save-Favorites {
    $settings.Favorites = @(foreach ($a in $script:favs) { [pscustomobject]@{ Addr = $a; Name = $script:favNames[$a] } })
    Save-Settings $settings
}
$menuCard = New-Object Windows.Forms.ContextMenuStrip
$menuCard.ShowImageMargin = $false
$itemFav = New-Object Windows.Forms.ToolStripMenuItem((L "Agregar a favoritos"))
$itemMark = New-Object Windows.Forms.ToolStripMenuItem((L "Marcar"))
[void]$menuCard.Items.AddRange(@($itemFav, $itemMark))
$itemFav.add_Click({
        $r = $menuCard.Tag; if (-not $r) { return }
        $a = [string]$r.Addr
        if ($script:favs.Contains($a)) { [void]$script:favs.Remove($a); $script:favNames.Remove($a) }
        else { [void]$script:favs.Add($a); $script:favNames[$a] = [string]$r.Nombre }
        Save-Favorites
        Request-CardRefresh $a
    })
$itemMark.add_Click({ $r = $menuCard.Tag; if ($r) { Request-Mark ([string]$r.Addr) } })
function Show-CardMenu($card, $pt) {
    $r = $card.Tag; if (-not $r) { return }
    $menuCard.Tag = $r
    $a = [string]$r.Addr
    if ($r.Valve) {
        $itemFav.Text = (L "Favoritos: no sirve en oficiales (cambian de puerto)"); $itemFav.Enabled = $false
    } else {
        $itemFav.Text = if ($script:favs.Contains($a)) { (L "Quitar de favoritos") } else { (L "Agregar a favoritos") }; $itemFav.Enabled = $true
    }
    $itemMark.Text = if ($script:marked.Contains($a)) { (L "Desmarcar") } else { (L "Marcar") }
    $menuCard.Show($card, $pt)
}
# El clic se atiende un instante después: la tarjeta tocada se reemplaza, y borrarla dentro de su propio
# evento de clic puede romper lo que Windows sigue haciendo con ese clic.
$script:markQueue = New-Object System.Collections.ArrayList
$markTimer = New-Object Windows.Forms.Timer
$markTimer.Interval = 15
$markTimer.add_Tick({
        $this.Stop()
        $todo = @($script:markQueue); $script:markQueue.Clear()
        foreach ($a in $todo) { if ($a.StartsWith('=')) { Update-Card $a.Substring(1) $false } else { Switch-Mark $a } }
    })
function Request-Mark([string]$addr) { [void]$script:markQueue.Add($addr); $markTimer.Stop(); $markTimer.Start() }
function Request-CardRefresh([string]$addr) { [void]$script:markQueue.Add("=$addr"); $markTimer.Stop(); $markTimer.Start() }
function Switch-Mark([string]$addr) {
    if (-not $addr) { return }
    if (-not $script:marked.Remove($addr)) { [void]$script:marked.Add($addr) }
    Update-Card $addr $script:marked.Contains($addr)
}
# Rehace la tarjeta de un server (marca o favorito cambiados). $toTop: subirla arriba de todo.
function Update-Card([string]$addr, [bool]$toTop) {
    $on = $toTop
    $old = @($list.Controls | Where-Object { $_ -is [L4dCard] -and $_.Tag -and [string]$_.Tag.Addr -eq $addr }) | Select-Object -First 1
    if (-not $old) { return }
    $idx = $list.Controls.GetChildIndex($old)
    $list.SuspendLayout()
    try {
        $card = New-Card $old.Tag
        $list.Controls.Add($card)
        # Marcado: arriba de todo. Desmarcado: se queda donde estaba hasta que la lista se reordene.
        $list.Controls.SetChildIndex($card, $(if ($on) { 0 } else { $idx }))
        if ($script:liveCards[$addr] -eq $old) { $script:liveCards[$addr] = $card }
        $list.Controls.Remove($old); $old.Dispose()
    } finally { $list.ResumeLayout() }
    if ($on) { $list.ScrollControlIntoView($card) }
}

# Una tarjeta armada con ~20 controles hace que al scrollear Windows no llegue a repintarlos y queden rayas
# "corridas". Por eso, ya armada, se "fotografía" entera en una sola imagen de fondo y solo quedan vivos los
# botones: al scrollear se mueven imágenes, que es instantáneo.
function Convert-CardToImage($card, [object[]]$keep, [scriptblock]$decorate) {
    try {
        $bmp = New-Object Drawing.Bitmap($card.Width, $card.Height)
        foreach ($k in $keep) { $k.Visible = $false }
        $card.DrawToBitmap($bmp, (New-Object Drawing.Rectangle(0, 0, $card.Width, $card.Height)))
        if ($decorate) { $gd = [Drawing.Graphics]::FromImage($bmp); $gd.SmoothingMode = 'AntiAlias'; try { & $decorate $gd $card.Width $card.Height } finally { $gd.Dispose() } }
        foreach ($k in $keep) { $k.Visible = $true }
        foreach ($ctl in @($card.Controls | Where-Object { $keep -notcontains $_ })) { $card.Controls.Remove($ctl); $ctl.Dispose() }
        $card.SetFace($bmp)
        $bmp.Dispose()
    } catch { foreach ($k in $keep) { $k.Visible = $true } }   # si falla, queda la tarjeta normal
}

function Show-Message([string]$text) {
    $l = New-Text $text $F.Body $C.Dim
    $l.Margin = New-Object Windows.Forms.Padding(4, 20, 0, 0)
    $list.Controls.Add($l)
}

# Cambios grandes (otra pestaña, otros filtros) sin parpadeo. Windows dibuja cada control por separado y,
# cuando la lista se corre (al sacar o poner la fila de filtros), arrastra los píxeles viejos: por un instante
# se ven tarjetas cortadas y textos encimados. Para evitarlo se tapa la ventana con una "foto" de cómo está,
# se rearma todo abajo, se cambia la foto por una del resultado final (de un saque) y recién ahí se destapa:
# lo que queda abajo es idéntico a la foto, así que no se nota nada.
$script:freeze = 0
$cover = New-Object Windows.Forms.PictureBox
$cover.Visible = $false; $cover.SizeMode = 'Normal'; $cover.BackColor = $C.Bg
$coverOff = New-Object Windows.Forms.Timer
$coverOff.Interval = 60
$coverOff.add_Tick({
        $this.Stop()
        $cover.Visible = $false
        $img = $cover.Image; $cover.Image = $null; if ($img) { $img.Dispose() }
    })
function Get-FormPicture {
    $sz = $form.ClientSize
    $bmp = New-Object Drawing.Bitmap($sz.Width, $sz.Height)
    $g = [Drawing.Graphics]::FromImage($bmp); $g.Clear($C.Bg); $g.Dispose()
    # De atrás para adelante, cada bloque en su lugar (la tapa no)
    $ctls = @($form.Controls | Where-Object { $_ -ne $cover -and $_.Visible })
    [array]::Reverse($ctls)
    foreach ($ctl in $ctls) {
        if ($ctl.Width -le 0 -or $ctl.Height -le 0) { continue }
        $part = New-Object Drawing.Bitmap($ctl.Width, $ctl.Height)
        $ctl.DrawToBitmap($part, (New-Object Drawing.Rectangle(0, 0, $ctl.Width, $ctl.Height)))
        $g = [Drawing.Graphics]::FromImage($bmp); $g.DrawImageUnscaled($part, $ctl.Left, $ctl.Top); $g.Dispose()
        $part.Dispose()
    }
    return $bmp
}
function Invoke-Frozen([scriptblock]$work) {
    $outer = $script:freeze -eq 0 -and $form.IsHandleCreated -and $form.Visible -and $form.WindowState -ne 'Minimized' -and -not $Screenshot
    if ($outer) {
        try {
            $coverOff.Stop()
            if (-not $form.Controls.Contains($cover)) { $form.Controls.Add($cover) }
            $old = $cover.Image
            $cover.Image = Get-FormPicture
            if ($old) { $old.Dispose() }
            $cover.Bounds = New-Object Drawing.Rectangle(0, 0, $form.ClientSize.Width, $form.ClientSize.Height)
            $cover.BringToFront(); $cover.Visible = $true; $cover.Update()
        } catch { $outer = $false }
    }
    $script:freeze++
    try { . $work }
    finally {
        $script:freeze--
        if ($outer) {
            try {
                $form.PerformLayout(); $list.PerformLayout()
                $old = $cover.Image
                $cover.Image = Get-FormPicture   # el resultado final, de una vez
                if ($old) { $old.Dispose() }
                $cover.Update()
            } catch {}
            $coverOff.Start()                    # destapar cuando lo de abajo ya se pintó igual
        }
    }
}
function Clear-List {
    $old = @($list.Controls | Where-Object { $_ -ne $spinPanel })
    $list.Controls.Clear()
    foreach ($ctl in $old) { $ctl.Dispose() }
}

# ---------------- spinner de carga (el de L4D2) ----------------
# Los cuadros salen del juego (materials/engine/l4d_spinner.vtf -> mapas\spinner_N.png, se extraen la
# primera vez). Si no están, se dibuja uno simple mientras tanto.
function Get-SpinnerFrames {
    $files = @(0..9 | ForEach-Object { Join-Path $mapDir "spinner_$_.png" } | Where-Object { Test-Path $_ })
    if ($files.Count -eq 10) {
        return @($files | ForEach-Object { $ms = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($_)); [Drawing.Image]::FromStream($ms) })
    }
    $frames = foreach ($k in 0..11) {
        $bmp = New-Object Drawing.Bitmap(64, 64); $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'
        $pen = New-Object Drawing.Pen($C.Accent, 6); $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
        $g.DrawArc($pen, 8, 8, 48, 48, $k * 30, 260); $g.Dispose(); $bmp
    }
    return @($frames)
}
$spinPanel = New-Object Windows.Forms.FlowLayoutPanel
$spinPanel.FlowDirection = 'TopDown'; $spinPanel.WrapContents = $false; $spinPanel.AutoSize = $true; $spinPanel.BackColor = $C.Bg
$spinPic = New-Object Windows.Forms.PictureBox
$spinPic.Size = New-Object Drawing.Size(64, 64); $spinPic.SizeMode = 'Zoom'; $spinPic.BackColor = $C.Bg
$spinText = New-Text (L "Buscando...") $F.Body $C.Dim
$spinText.Margin = New-Object Windows.Forms.Padding(0, 10, 0, 0)
$spinPanel.Controls.AddRange(@($spinPic, $spinText))
$script:spinFrames = @(Get-SpinnerFrames); $script:spinIdx = 0
$spinTimer = New-Object Windows.Forms.Timer
$spinTimer.Interval = 80
$spinTimer.add_Tick({
        $script:spinIdx = ($script:spinIdx + 1) % $script:spinFrames.Count
        $spinPic.Image = $script:spinFrames[$script:spinIdx]
    })
function Show-Spinner([string]$text) {
    $spinText.Text = $text
    $spinPic.Image = $script:spinFrames[0]
    # Centrado en la lista
    $spinPanel.Margin = New-Object Windows.Forms.Padding([math]::Max(0, [int](($list.ClientSize.Width - 260) / 2)), [math]::Max(20, [int]($list.ClientSize.Height / 2 - 70)), 0, 0)
    $spinPic.Margin = New-Object Windows.Forms.Padding(98, 0, 0, 0)
    $spinText.AutoSize = $false; $spinText.Width = 260; $spinText.TextAlign = 'MiddleCenter'
    if (-not $list.Controls.Contains($spinPanel)) { $list.Controls.Add($spinPanel) }
    $spinTimer.Start()
}
function Hide-Spinner {
    $spinTimer.Stop()
    if ($list.Controls.Contains($spinPanel)) { $list.Controls.Remove($spinPanel) }
}

# ---------------- filtros sobre la ultima busqueda ----------------
$script:view = if ($View -in 'servers', 'lobbies') { $View } elseif ($settings.View -eq 'lobbies') { 'lobbies' } else { 'servers' }
$script:results = @{ servers = $null; lobbies = $null }   # ultima busqueda de cada vista
$script:times = @{ servers = ''; lobbies = '' }
$script:bulkCheck = $false

function Get-SelectedCampaigns { return @($campItems.Values | Where-Object { $_.Checked } | ForEach-Object { $_.Tag }) }

function Update-CampButton {
    $sel = @(Get-SelectedCampaigns)
    $itemAll.Checked = ($sel.Count -eq 0)
    $btnCamp.Value = switch ($sel.Count) {
        0 { (L "Todas") }
        1 { $campItems[$sel[0]].Text }
        default { (L "{0} campañas") -f $sel.Count }
    }
    $btnCamp.Fit(); Update-ChipLayout
}

# Quien hostea: las salas lo dicen (official/dedicated/listen); en la lista de Steam solo hay servers
# dedicados, y los oficiales se reconocen por el nombre.
function Get-HostKind($r) {
    if ($r.Kind -eq 'lobby') { return [string]$r.Server }
    if ($r.Valve) { return 'official' }
    return 'dedicated'
}

# Que se juega: ZoneMod (por el nombre), competitivo (tag confogl) o vanilla. Las salas de espera son siempre vanilla.
function Get-ModeKind($r) {
    if ($r.ZoneMod) { return 'zonemod' }
    if ($r.Competitive) { return 'competitivo' }
    return 'vanilla'
}

function Get-Picked($pick) { return @($pick.Items.Values | Where-Object { $_.Checked } | ForEach-Object { $_.Tag }) }

function Update-PickButton($pick) {
    $sel = @(Get-Picked $pick)
    $pick.All.Checked = ($sel.Count -eq 0)
    $pick.Button.Value = if ($sel.Count -eq 0 -or $sel.Count -eq $pick.Items.Count) { (L "Todos") }
    else { ($sel | ForEach-Object { $pick.Items[$_].Text }) -join ' + ' }
    $pick.Button.Fit(); Update-ChipLayout
}

function Test-ServerType($r, $modes, $hosts) {
    return ($modes.Count -eq 0 -or $modes -contains (Get-ModeKind $r)) -and ($hosts.Count -eq 0 -or $hosts -contains (Get-HostKind $r))
}

# Baja en segundo plano las portadas de la Workshop que faltan y redibuja al terminar
function Request-WorkshopImages {
    $ids = @($script:wsPending.Keys)
    if (-not $ids.Count -or $script:busy['wsimg']) { return }
    $script:wsPending = @{}
    foreach ($id in $ids) { $script:wsTried[$id] = $true }
    Start-Async 'wsimg' { param($ids, $dir) Get-WorkshopImages $ids $dir } @([string[]]$ids, $mapDir) {
        param($res, $err)
        $titles = Get-First $res
        if ($titles) { foreach ($k in @($titles.Keys)) { $script:customIx.Titles[$k] = $titles[$k] } }
        Save-CustomIndex $script:customIx $customFile
        $script:imgCache = @{}
        Show-Rows
    }
}

# Rehace el indice mapa -> Workshop con los addons instalados
function Update-AddonMaps($addons) {
    $script:customIx.Addons = $addons
    $maps = @{}
    foreach ($id in $addons.Keys) { foreach ($m in @($addons[$id].Maps)) { if ($m) { $maps[([string]$m).ToLower()] = $id } } }
    $script:customIx.Maps = $maps
    Save-CustomIndex $script:customIx $customFile
}

function Show-Rows {
    if ($null -eq $script:results[$script:view]) { return }
    Invoke-Frozen { Show-RowsCore }
}
# Orden "ideal" (experimental): puntaje = ping + 30 por cada lugar de más (después de entrar el grupo)
# + 60 por cada escalón de duda (Seguro / Probable / Depende). Menor es mejor. Las salas no tienen ping:
# las de tu región cuentan como 60 ms y las de otra como 200.
function Get-IdealScore($r, [int]$party) {
    $extra = [math]::Max(0, [int]$r.Max - [int]$r.Humans - $party)
    $ping = if ($r.Kind -eq 'lobby') { if ($r.Near) { 60 } else { 200 } } else { [int]$r.Ping }
    return $ping + 30 * $extra + 60 * [int]$r.Rank + 150 * [int][bool]$r.Idle   # sin partida armada: casi al final
}
function Get-IdealOrder($rows, [int]$party) {
    return @($rows | Sort-Object { Get-IdealScore $_ $party }, Ping)
}
# --- lista que se va llenando mientras busca ---
# La búsqueda manda las filas por tandas: cada tarjeta nueva se arma y se pone en su lugar según el orden.
# Al terminar, la lista se rearma de una con los datos definitivos (tapada con la foto, sin parpadeo).
$script:liveRows = New-Object System.Collections.ArrayList
$script:liveCards = @{}
$script:liveIndex = @{}   # addr -> lugar en liveRows (una fila que vuelve a llegar reemplaza a la anterior)
$script:liveTaken = 0
function Reset-LiveRows { $script:liveRows.Clear(); $script:liveCards = @{}; $script:liveIndex = @{}; $script:liveTaken = 0 }
# Si una fila se muestra con los filtros de ahora. Las marcadas siempre (para no perderlas de vista).
function Test-RowShown($r, $sel, $modes, $hosts) {
    if ($r.OtherMode) { return $false }   # no es del modo de juego elegido
    if (Test-Marked $r) { return $true }
    return ($sel.Count -eq 0 -or $sel -contains $r.Campaign) -and (Test-ServerType $r $modes $hosts) -and
    ($chkFriendsOnly.Checked -or -not $r.FriendsOnly) -and ($chkMutation.Checked -or -not $r.Mutation)
}
function Add-LiveRows {
    $state = $script:searchState
    if (-not $state -or -not $state.Rows -or $state.Rows.Count -le $script:liveTaken) { return }
    # Una fila de un server que ya llegó es su versión nueva (un oficial ya verificado): su tarjeta se rehace
    $dirty = New-Object 'System.Collections.Generic.HashSet[string]'
    while ($script:liveTaken -lt $state.Rows.Count) {
        $r = $state.Rows[$script:liveTaken]; $script:liveTaken++
        $a = [string]$r.Addr
        if ($script:liveIndex.ContainsKey($a)) { $script:liveRows[$script:liveIndex[$a]] = $r; [void]$dirty.Add($a) }
        else { $script:liveIndex[$a] = $script:liveRows.Count; [void]$script:liveRows.Add($r) }
    }
    if ($script:view -ne 'servers') { return }   # se muestran al volver a la pestaña (con la próxima tanda o al terminar)
    $sel = @(Get-SelectedCampaigns)
    $modes = @(Get-Picked $pickMode); $hosts = @(Get-Picked $pickHost)
    $added = 0
    $list.SuspendLayout()
    try {
        foreach ($r in $script:liveRows) {
            $show = Test-RowShown $r $sel $modes $hosts
            $old = $script:liveCards[$r.Addr]
            $alive = $old -and -not $old.IsDisposed   # (si cambiaste de pestaña, la tarjeta vieja se borró)
            if ($alive -and ($dirty.Contains([string]$r.Addr) -or -not $show)) {
                $list.Controls.Remove($old); $old.Dispose(); $script:liveCards.Remove($r.Addr); $alive = $false; $added++
            }
            if (-not $show -or $alive) { continue }
            if ($added -eq 0) { Hide-Spinner }   # el avance sigue abajo, en la barra de estado
            if (-not $script:cardsWidth) { $script:cardsWidth = Get-CardWidth }
            $card = New-Card $r
            $script:liveCards[$r.Addr] = $card
            $list.Controls.Add($card)
            $added++
        }
        if ($added) {
            # Cada tarjeta a su lugar según el orden de la lista (las marcadas arriba)
            $shown = @($script:liveRows | Where-Object { $script:liveCards[$_.Addr] -and -not $script:liveCards[$_.Addr].IsDisposed })
            $ordered = Get-SortedRows $shown
            $ordered = Select-MarkedFirst $ordered
            $i = 0
            foreach ($r in $ordered) { $list.Controls.SetChildIndex($script:liveCards[$r.Addr], $i); $i++ }
        }
    } finally { $list.ResumeLayout() }
}
function Show-RowsCore {
    $all = $script:results[$script:view]
    $lobbies = $script:view -eq 'lobbies'
    $sel = @(Get-SelectedCampaigns)
    $modes = @(Get-Picked $pickMode); $hosts = @(Get-Picked $pickHost)
    $showFriendsOnly = $chkFriendsOnly.Checked; $showMutation = $chkMutation.Checked
    $rows = @($all | Where-Object { Test-RowShown $_ $sel $modes $hosts })
    if ($script:sortMode -ne 'safe') { $rows = @(Get-SortedRows $rows) }   # "más seguros" es el orden en que ya vienen
    if (-not $lobbies) { $rows = Select-MarkedFirst $rows }
    Clear-List
    $list.SuspendLayout()
    $script:cardsWidth = Get-CardWidth
    foreach ($r in $rows) { $list.Controls.Add((New-Card $r)) }
    $list.ResumeLayout()
    Request-WorkshopImages
    if ($all.Count -eq 0 -or ($script:game -ne 'versus' -and $rows.Count -eq 0)) {
        $gm = L $gameModes[$script:game]
        if ($script:game -ne 'versus') {
            Show-Message $(if ($lobbies) { (L 'No hay salas de espera de {0} con lugar para ustedes ahora. Se juega mucho menos que el versus: mirá también en Partidas en curso o probá en un rato.') -f $gm.ToLower() } else { (L 'No hay partidas de {0} con lugar para ustedes ahora. Se juega mucho menos que el versus: mirá también en Salas de espera o probá en un rato.') -f $gm.ToLower() })
        } else {
            Show-Message $(if ($lobbies) { (L "No hay salas de espera de versus con lugar para ustedes ahora. Probá de nuevo en un rato.") }
                else { (L "No hay servers con lugar. Probá subir el ping máximo o buscar de nuevo en un rato.") })
        }
    } elseif ($rows.Count -eq 0) {
        $onlyComp = $modes.Count -and $modes -notcontains 'vanilla'
        $wantsRare = ($sel -contains 'custom') -or $onlyComp
        if ($lobbies -and $onlyComp) {
            Show-Message (L "Las salas de espera son partidas comunes del juego: no hay ZoneMod ni competitivos. Para eso mirá `"Partidas en curso`".")
        } elseif (-not $lobbies -and $hosts.Count -eq 1 -and $hosts[0] -eq 'listen') {
            Show-Message (L "Las partidas en curso de la lista de Steam son todas de servers dedicados. Las que hostea un jugador aparecen en `"Salas de espera`".")
        } elseif (-not $lobbies -and $wantsRare -and $numPing.Value -lt 200) {
            Show-Message (L "Nada con estos filtros. Casi todos los servers ZoneMod y de mapas custom están en EE.UU. (150-190 ms): subí el ping máximo a 200 y tocá Buscar.")
        } else { Show-Message (L "Nada coincide con estos filtros ahora. Probá con otra campaña, modo o tipo de server.") }
    }
    $seguros = @($rows | Where-Object { $_.Rank -eq 0 }).Count
    $what = if ($lobbies) { (L "salas de espera") } else { 'servers' }
    $hidden = @($all | Where-Object { ($_.FriendsOnly -and -not $showFriendsOnly) -or ($_.Mutation -and -not $showMutation) }).Count
    $hiddenTxt = if ($hidden) { ((L "  {0} ocultos (solo amigos / mutaciones).") -f $hidden) } else { '' }
    $status.Text = ((L "Mostrando {0} de {1} {2} ({3} seguros).{4}  Última búsqueda: {5}") -f $($rows.Count), $($all.Count), $what, $seguros, $hiddenTxt, $($script:times[$script:view]))
    $tab = if ($lobbies) { $btnViewLobbies } else { $btnViewServers }   # la pestaña muestra cuántos hay
    $tab.Badge = [string]$rows.Count; Update-HeaderLayout
    if (-not $lobbies -and $script:serverStats -and $script:serverStats.contestaron) {
        # En la barra va el resumen; el detalle de lo que quedó afuera, al pasar el mouse
        $full = Get-ServerFunnelText $all $rows $showFriendsOnly $showMutation $seguros
        $parts = $full -split '  (?=Afuera:|Ocultos:|Filtered out:|Hidden:)'
        $status.Text = $parts[0] + $(if ($parts.Count -gt 1) { '   ⓘ' })
        $tips.SetToolTip($status, ($full -replace '  (?=Afuera:|Ocultos:|Filtered out:|Hidden:|\d)', "`n"))
    }
    # Marcados que esta búsqueda ya no trajo (se llenaron, quedaron sin gente o dejaron de contestar)
    if (-not $lobbies -and $script:marked.Count) {
        $inList = @{}; foreach ($r in $all) { $inList[[string]$r.Addr] = $true }
        $gone = @($script:marked | Where-Object { -not $inList[$_] }).Count
        if ($gone) { $status.Text = $(if ($gone -eq 1) { L '1 marcado ya no aparece (se llenó o se vació).' } else { (L '{0} marcados ya no aparecen (se llenaron o se vaciaron).') -f $gone }) + '  ' + $status.Text }
    }
    # Favoritos que no están ahora (llenos, vacíos o apagados): se nombran, así sabés que se buscaron
    if (-not $lobbies -and $script:favs.Count -and $script:serverStats) {
        $inList = @{}; foreach ($r in $all) { $inList[[string]$r.Addr] = $true }
        $favOut = @($script:favs | Where-Object { -not $inList[$_] } | ForEach-Object { if ($script:favNames[$_]) { $script:favNames[$_] } else { $_ } })
        if ($favOut.Count) { $status.Text = ((L "Favoritos sin lugar ahora: {0}.  {1}") -f $($favOut -join ', '), $($status.Text)) }
    }
    $tips.SetToolTip($status, $status.Text)   # completo al pasar el mouse, por si no entra
}

# Por qué hay pocos servers: de los que contestaron, cuántos quedaron afuera y por qué (lo que más recorta primero)
function Get-ServerFunnelText($all, $rows, [bool]$showFriendsOnly, [bool]$showMutation, [int]$seguros) {
    $s = $script:serverStats
    # Base: servers versus con gente (los vacíos, de otro modo/juego o con contraseña no cuentan: no hay nada que cambiar)
    $names = [ordered]@{ ping = ((L "a más de {0} ms") -f $($s.maxping)); lugar = (L "sin lugar para ustedes"); grande = (L "de más de 8") }
    $base = $all.Count + @($names.Keys | ForEach-Object { [int]$s[$_] } | Measure-Object -Sum).Sum
    $out = @($names.Keys | Where-Object { [int]$s[$_] -gt 0 } | Sort-Object { - [int]$s[$_] } | ForEach-Object { "$([int]$s[$_]) $($names[$_])" })
    $fo = @($all | Where-Object { $_.FriendsOnly -and -not $showFriendsOnly }).Count
    $mu = @($all | Where-Object { $_.Mutation -and -not $showMutation -and -not ($_.FriendsOnly -and -not $showFriendsOnly) }).Count
    $byFilter = [math]::Max(0, $all.Count - $rows.Count - $fo - $mu)
    $hid = @()
    if ($fo) { $hid += ((L "{0} de solo amigos") -f $fo) }
    if ($mu) { $hid += ((L "{0} mutaciones") -f $mu) }
    if ($byFilter) { $hid += ((L "{0} por campaña / modo / server") -f $byFilter) }
    $gm = if ($script:game -eq 'versus') { 'versus' } else { (L 'de {0}') -f (L $gameModes[$script:game]).ToLower() }
    $txt = ((L "Mostrando {0} de {1} servers {2} con gente ({3} seguros).") -f $($rows.Count), $base, $gm, $seguros)
    # Versus realista / supervivencia: solo cuentan los oficiales con sala de ese modo (la base sería todo el versus)
    if ($script:game -match '^mutation') { return ((L "Mostrando {0} partidas {1} ({2} seguras): son oficiales de Valve con sala pública de ese modo.  {3}") -f $($rows.Count), $gm, $seguros, $($script:times.servers)) }
    if ($out.Count) { $txt += (L '  Afuera: {0}.') -f ($out -join ', ') }
    if ($hid.Count) { $txt += (L '  Ocultos: {0}.') -f ($hid -join ', ') }
    return "$txt  $($script:times.servers)"
}

# Las tarjetas de la otra pestaña se guardan armadas: volver a una pestaña es instantáneo mientras no
# cambien los resultados, los filtros, cuántos son ni las imágenes (si algo cambió, se rearman).
$script:cardCache = @{}
function Get-CardKey([string]$v) {
    $id = { param($o) if ($null -eq $o) { 0 } else { [Runtime.CompilerServices.RuntimeHelpers]::GetHashCode($o) } }
    return @((& $id $script:results[$v]), ((Get-SelectedCampaigns) -join ','), ((Get-Picked $pickMode) -join ','),
        ((Get-Picked $pickHost) -join ','), $chkFriendsOnly.Checked, $chkMutation.Checked, $script:sortMode, [int]$numParty.Value,
        (& $id $script:imgCache), (Get-CardWidth), (@($script:marked) -join ','), (@($script:favs) -join ',')) -join '|'
}
function Remove-CardCache([string]$v) {
    $entry = $script:cardCache[$v]   # (no usar $c: en PowerShell es lo mismo que $C, la paleta de colores)
    if ($entry) { foreach ($ctl in $entry.Controls) { $ctl.Dispose() } }
    $script:cardCache.Remove($v)
}

function Set-View([string]$v) { Invoke-Frozen { Set-ViewCore $v } }
function Set-ViewCore([string]$v) {
    $prev = $script:view
    $script:view = $v
    foreach ($b in $btnViewServers, $btnViewLobbies) { $b.Active = $b.Tag -eq $v; $b.Invalidate() }
    # Ping, servers grandes, solo amigos y mutaciones no aplican a las salas de espera (las listadas son
    # siempre publicas y versus): ahi esos filtros no se muestran, en vez de verse apagados y grises.
    $chipPing.Visible = $v -eq 'servers'; $btnFilters.Visible = $v -eq 'servers'
    $filterPanel.Visible = $script:filtersOpen -and $v -eq 'servers'
    Update-ChipLayout

    # Guardar las tarjetas de la pestaña que se deja (si no está buscando)
    $kept = @($list.Controls | Where-Object { $_ -ne $spinPanel })
    if ($prev -ne $v -and $null -ne $script:results[$prev] -and $kept.Count -and -not $list.Controls.Contains($spinPanel)) {
        Remove-CardCache $prev
        $script:cardCache[$prev] = @{ Key = (Get-CardKey $prev); Controls = $kept; Status = $status.Text; Scroll = $list.VerticalScroll.Value }
        $list.Controls.Clear()
    } else { Clear-List }

    $entry = $script:cardCache[$v]   # (no usar $c: en PowerShell es lo mismo que $C, la paleta de colores)
    if ($entry -and $null -ne $script:results[$v] -and $entry.Key -eq (Get-CardKey $v)) {
        $script:cardCache.Remove($v)
        $list.SuspendLayout()
        $script:cardsWidth = Get-CardWidth
        $list.Controls.AddRange([Windows.Forms.Control[]]$entry.Controls)
        $list.ResumeLayout()
        $list.AutoScrollPosition = New-Object Drawing.Point(0, $entry.Scroll)
        $status.Text = $entry.Status
        return
    }
    Remove-CardCache $v
    if ($null -ne $script:results[$v]) { Show-Rows }
    elseif ($btnSearch.Enabled) { $btnSearch.PerformClick() }
}
# Si cambia cuántos son (a mano o porque se sumó alguien al grupo), recalcular lo que se ve
$script:lobbyJson = $null; $script:lobbyJsonParty = 0
$partyTimer = New-Object Windows.Forms.Timer
$partyTimer.Interval = 800   # esperar a que dejen de tocar las flechitas
$partyTimer.add_Tick({
        $this.Stop()
        $p = [int]$numParty.Value
        # Salas: si ya las pedimos para un grupo igual o más chico, alcanza con volver a filtrar
        if ($script:lobbyJson -and $p -ge $script:lobbyJsonParty) {
            $script:results.lobbies = @(ConvertTo-LobbyRows $script:lobbyJson $p $false)
        } else { $script:results.lobbies = $null }
        $script:results.servers = $null   # el veredicto de los servers depende del tamaño: rehacer
        if ($null -ne $script:results[$script:view]) { Show-Rows }
        elseif ($btnSearch.Enabled) { $btnSearch.PerformClick() }
    })
$numParty.add_ValueChanged({ Update-PartyLabel; $partyTimer.Stop(); $partyTimer.Start() })
$btnViewServers.add_Click({ if ($script:view -ne 'servers') { Set-View 'servers' } })
$btnViewLobbies.add_Click({ if ($script:view -ne 'lobbies') { Set-View 'lobbies' } })

$btnCamp.add_Click({ Show-ChipMenu $btnCamp $menuCamp })
$itemAll.add_Click({
        $script:bulkCheck = $true
        foreach ($it in $campItems.Values) { $it.Checked = $false }
        $script:bulkCheck = $false
        Update-CampButton; Show-Rows
    })
foreach ($it in $campItems.Values) {
    $it.add_CheckedChanged({ if (-not $script:bulkCheck) { Update-CampButton; Show-Rows } })
}
$chkFriendsOnly.add_CheckedChanged({ Show-Rows })
$chkMutation.add_CheckedChanged({ Show-Rows })
$chkIdeal.add_CheckedChanged({ Show-Rows })
foreach ($pick in $pickMode, $pickHost) {
    $pick.Button.add_Click({ Show-ChipMenu $this $this.Tag.Menu })
    $pick.All.add_Click({
            $p = $this.Owner.Tag
            $p.Bulk = $true
            foreach ($it in $p.Items.Values) { $it.Checked = $false }
            $p.Bulk = $false
            Update-PickButton $p; Show-Rows
        })
    foreach ($it in $pick.Items.Values) {
        $it.add_CheckedChanged({ $p = $this.Owner.Tag; if (-not $p.Bulk) { Update-PickButton $p; Show-Rows } })
    }
    Update-PickButton $pick
}
Update-CampButton

# Las tarjetas son imágenes: si cambia el ancho de la ventana se vuelven a armar (cuando se termina de
# agrandar/achicar, no en cada pixel del arrastre).
$script:cardsWidth = 0
$resizeTimer = New-Object Windows.Forms.Timer
$resizeTimer.Interval = 200
$resizeTimer.add_Tick({
        $this.Stop()
        if ((Get-CardWidth) -ne $script:cardsWidth -and @($list.Controls | Where-Object { $_ -is [L4dCard] }).Count) { Show-Rows }
    })
$list.add_Resize({ $resizeTimer.Stop(); $resizeTimer.Start() })
# Al scrollear, pintar ya mismo lo que quedó al descubierto (UPDATENOW | ALLCHILDREN), sin esperar turno
$list.add_Scroll({ [void][L4dShell.Redraw]::RedrawWindow($list.Handle, [IntPtr]::Zero, [IntPtr]::Zero, 0x0180) })
$list.add_MouseWheel({ [void][L4dShell.Redraw]::RedrawWindow($list.Handle, [IntPtr]::Zero, [IntPtr]::Zero, 0x0180) })

# ---------------- acciones ----------------
# Traer el juego al frente (y sacarlo de minimizado) al tocar Unirme. Si el juego todavía no está abierto,
# Steam lo abre y aparece adelante solo.
if (-not ('L4dShell.Focus' -as [type])) {
    Add-Type -Name Focus -Namespace L4dShell -MemberDefinition ('[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);' +
        '[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);' +
        '[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);' +
        '[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();')
}
function Show-Game {
    $g = Get-Process left4dead2 -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
    if (-not $g) { return $false }
    $h = $g.MainWindowHandle
    if ([L4dShell.Focus]::IsIconic($h)) { [void][L4dShell.Focus]::ShowWindow($h, 9) }   # 9 = restaurar
    [void][L4dShell.Focus]::SetForegroundWindow($h)
    return $true
}
$gameFront = New-Object Windows.Forms.Timer
$gameFront.Interval = 1200
$gameFront.add_Tick({
        # Segundo intento, por si Steam se quedó con el foco al procesar el link
        $this.Stop()
        $g = Get-Process left4dead2 -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($g -and [L4dShell.Focus]::GetForegroundWindow() -ne $g.MainWindowHandle) { [void](Show-Game) }
    })

function Invoke-Join([string]$link) {
    Write-AppLog "Unirme (botón): $link"
    Start-Process $link
    Send-GoSignal $link
    if (Show-Game) { $gameFront.Stop(); $gameFront.Start() }
    if ($link -like 'steam://joinlobby/*') {
        $status.Text = (L "Entrando a la sala...  Tus amigos del grupo te siguen solos.")
    } else {
        $status.Text = ((L "Entrando a {0}...  Si quedan en equipos distintos: ESC > Cambiar de equipo.") -f $($link -replace '^steam://connect/'))
    }
}

# Sos el líder de un grupo y tocaste Unirme: avisar a tu grupo adónde vas, para que entren al instante
# (sin esto, sus apps se enteran cuando Steam les pasa dónde estás: 1-3 s más la confirmación de 2 s).
# El aviso viaja por dos caminos y la app del que sigue va con el que llega primero:
# - tu estado de Steam ("rich presence", solo lo ven tus amigos), escrito por el vigía: la base, siempre anda;
# - el canal secreto de ntfy.sh de tu grupo: a veces llega medio segundo antes. Si ntfy falla, no pasa nada.
function Send-GoSignal([string]$link) {
    if (-not $script:me -or $script:groupLeader -or $Screenshot -or $env:L4D2_TEST_NOGROUP) { return }
    $go = if ($link -match '^steam://joinlobby/550/(\d+)') { "lobby:$($Matches[1])" } elseif ($link -match '^steam://connect/(\d{1,3}(?:\.\d{1,3}){3}:\d+)$') { "connect:$($Matches[1])" } else { '' }
    if (-not $go) { return }
    $t = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    if (Send-WatcherCommand "RP $go|$t") { Write-AppLog "Aviso por Steam: $go" }
    if ($script:groupCount -lt 2 -or (Test-NtfyPaused)) { return }
    $script:goSent++
    $body = @{ h = (Get-SidHash $script:me); go = $go; t = $t } | ConvertTo-Json -Compress
    Start-Async "go$($script:goSent)" {
        param($ch, $body)
        [void](Invoke-RestMethod -Method Post -Uri "https://ntfy.sh/$ch" -TimeoutSec 5 -Body ([Text.Encoding]::UTF8.GetBytes($body)) -ContentType 'text/plain; charset=utf-8')
    } @($script:myChannel, $body) {
        param($res, $err)
        if ($err) { Write-AppLog "No pude avisarle a tu grupo por ntfy (igual le llega por Steam): $err"; Set-NtfyError $err }
    }
    Write-AppLog "Aviso por ntfy: $go"
}
$script:goSent = 0

function Copy-Link([string]$link) {
    $text = if ($link -like 'steam://connect/*') { $a = $link -replace '^steam://connect/'; ((L "{0}   (pegalo en Win+R)   o en la consola del juego: connect {1}") -f $link, $a) }
    else { ((L "{0}   (pegalo en Win+R con el juego abierto)") -f $link) }
    [Windows.Forms.Clipboard]::SetText($text)
    $status.Text = (L "Link copiado. Pegáselo a tus amigos (Discord/WhatsApp).")
}

# Elegiste otro modo de juego: las listas de los dos modos ya no sirven. Se busca de nuevo en la pestaña
# que estás viendo (la otra se busca sola al abrirla). Si había una búsqueda en curso, al terminar se
# descarta y se busca de nuevo con el modo nuevo.
function Set-Game([string]$g) {
    if (-not $gameModes.Contains($g) -or $g -eq $script:game) { return }
    $script:game = $g; $settings.Game = $g
    Update-GameButton
    Write-AppLog "Modo de juego: $($gameModes[$g])"
    $script:results.servers = $null; $script:results.lobbies = $null
    $script:lobbyJson = $null
    Remove-CardCache 'servers'; Remove-CardCache 'lobbies'
    if ($btnSearch.Enabled) { $btnSearch.PerformClick() }
    else { $status.Text = ((L "Cambiaste a {0}: busco de nuevo apenas termine esta búsqueda.") -f (L $gameModes[$g])) }
}

function Stop-Searching {
    Hide-Spinner
    $form.Cursor = 'Default'
    $btnSearch.Enabled = $true; $btnSearch.Text = (Get-UiText (L "Buscar"))
}

$btnSearch.add_Click({
        $btnSearch.Enabled = $false; $btnSearch.Text = (Get-UiText (L "Buscando..."))
        $script:searchedAt[$script:view] = Get-Date
        $form.Cursor = 'AppStarting'
        Clear-List
        Show-Spinner $(if ($script:view -eq 'lobbies') { (L "Buscando salas de espera...") } else { (L "Buscando partidas en curso...") })
        if ($script:view -eq 'lobbies') {
            # Las salas se piden a Steam en un proceso aparte (en segundo plano: la ventana no se traba)
            $status.Text = ((L "Pidiéndole a Steam las salas de espera de {0}...") -f (L $gameModes[$script:game]).ToLower())
            $script:lobbyArgs = @{ Party = [int]$numParty.Value; HideValve = $false; Game = $script:game }   # el $done corre en otro alcance
            Start-Async 'lobbies' { param($p, $dir, $game) Get-LobbyJson $p $dir $game } @($script:lobbyArgs.Party, $here, $script:game) {
                param($res, $err)
                Stop-Searching
                if ($script:lobbyArgs.Game -ne $script:game) { $btnSearch.PerformClick(); return }   # cambiaste de modo mientras buscaba
                if ($err) { $status.Text = "Error: $(Convert-FinderText ([string]$err))"; return }
                $script:lobbyJson = [string](Get-First $res); $script:lobbyJsonParty = $script:lobbyArgs.Party
                try { if (Update-CustomIndexFromLobbies $script:customIx $script:lobbyJson) { Save-CustomIndex $script:customIx $customFile } } catch {}
                try { $script:results.lobbies = @(ConvertTo-LobbyRows $script:lobbyJson $script:lobbyArgs.Party $script:lobbyArgs.HideValve) }
                catch { $status.Text = "Error: $($_.Exception.Message)"; return }
                $script:times.lobbies = Get-Date -Format 'HH:mm'
                if ([int]$numParty.Value -ne $script:lobbyArgs.Party) { $partyTimer.Stop(); $partyTimer.Start() }   # el grupo cambio mientras buscaba
                if ($script:view -eq 'lobbies') { Show-Rows }
            }
            return
        }

        # La busqueda corre en otro hilo: la ventana sigue respondiendo y abajo se ve el avance
        # Rows: las filas que la búsqueda va encontrando (la ventana las muestra a medida que llegan)
        $script:searchState = [hashtable]::Synchronized(@{ Game = $script:game; Msg = (L "Pidiendo la lista de servidores a Steam..."); Rows = [Collections.ArrayList]::Synchronized((New-Object Collections.ArrayList)); Stats = [hashtable]::Synchronized(@{}) })
        Reset-LiveRows
        $status.Text = Convert-FinderText $script:searchState.Msg
        Start-Async 'servers' {
            param($finder, $p, $ping, $big, $valve, $state, $favs, $game)
            $ErrorActionPreference = 'Stop'
            $here = Split-Path -Parent $finder
            # La app busca igual para todos: solo con Steam (y la última lista buena), nunca con API key,
            # aunque haya un apikey.txt en la carpeta. Este archivo no existe a propósito.
            $keyFile = Join-Path $here 'sin-api-key.txt'
            # Cargar solo la parte de busqueda de finder.ps1 (sin abrir otra ventana)
            $src = [IO.File]::ReadAllText($finder)
            $a = $src.IndexOf('# >>> BUSQUEDA'); $b = $src.IndexOf('# <<< BUSQUEDA')
            . ([scriptblock]::Create($src.Substring($a, $b - $a)))
            Find-Servers $p $ping $big $valve { param($m) $state.Msg = $m } { param($rows) foreach ($x in $rows) { [void]$state.Rows.Add($x) } } $state.Stats $favs $game
        } @((Join-Path $here 'finder.ps1'), [int]$numParty.Value, [int]$numPing.Value, [bool]$chkBig.Checked, $false, $script:searchState, [string[]]@($script:favs), $script:game) {
            param($res, $err)
            Stop-Searching
            # Cambiaste de modo mientras buscaba: esta lista ya no sirve, se busca de nuevo
            if ($script:searchState.Game -ne $script:game) { Reset-LiveRows; if ($script:view -eq 'servers') { $btnSearch.PerformClick() } else { $script:results.servers = $null }; return }
            Add-LiveRows   # las últimas que hayan llegado
            if ($err) {
                if ($script:view -eq 'servers') { Clear-List }
                Reset-LiveRows
                $status.Text = "Error: $(Convert-FinderText ([string]$err))"; return
            }
            $script:results.servers = @($res | ForEach-Object { $_ })
            $script:serverStats = @{}; foreach ($k in @($script:searchState.Stats.Keys)) { $script:serverStats[$k] = $script:searchState.Stats[$k] }
            $script:times.servers = Get-Date -Format 'HH:mm'
            # La lista definitiva reemplaza a la que se fue llenando (los oficiales ya verificados)
            if ($script:view -eq 'servers') { Show-Rows }
            Reset-LiveRows
        }
    })

# ---------------- seguir a un amigo de Steam ----------------
# El que juega (con API key) transmite en que server/lobby esta; los que siguen solo escuchan (sin key).
$script:me = Get-MySteamId

$script:followLobby = ''
$script:joinedServer = ''   # ultimo server al que te llevó (no se borra al destildar)
$script:pendingAction = ''; $script:pendingSince = Get-Date; $script:leaderState = ''; $script:leaderLobby = ''; $script:followedFor = ''; $script:myName = ''
$script:lobbyJoinedAt = [datetime]::MinValue
$script:shareState = ''
$script:shareSentAt = [datetime]::MinValue
$script:friendsQuiet = $false

# ---------------- grupo ----------------
# Como en los juegos de hoy: un grupo tiene un líder y los demás lo siguen. Te unís desde "Unirse a un
# amigo" (si ese amigo ya estaba en un grupo, entrás a ese grupo) y la app te lleva a donde vaya el líder.
# Seguís en el grupo hasta tocar "Salir" (o cerrar la app). La tecla (F5) solo pausa el seguimiento.
# Si se unen a vos, sos el líder: no hace falta hacer nada.
$script:groupLeader = if ($settings.SteamFollow -and $settings.FollowSteamId) { [string]$settings.FollowSteamId } else { '' }
$script:followPaused = $false
$script:friendByHash = @{}
$script:friendNameById = @{}
$script:partyMap = @{}   # huella -> huella de a quien sigue (de los avisos de cada app)
$script:groupKey = $null
$script:groupCount = 0
$script:seenInGroup = @{}   # huella -> última vez que estuvo en el grupo
$script:groupData = @()
$script:avatars = @{}
$script:avatarTried = @{}

function Get-FriendName([string]$sid) {
    if (-not $sid) { return '?' }
    if ($sid -eq $script:me) { return (L "Vos") }
    $fr = $script:friendByHash[(Get-SidHash $sid)]
    if ($fr) { return $fr.Name }
    if ($script:friendNameById[$sid]) { return $script:friendNameById[$sid] }
    return (L "Amigo")
}

function Test-Following { return ([bool]$script:groupLeader -and -not $script:followPaused) }

# El grupo viaja por tu estado de Steam ("rich presence": solo lo ven tus amigos, y Steam se lo pasa al
# instante). Mientras el juego está abierto, el vigía escribe ahí dos datos de la app:
#   q4d_f  = a quién seguís (huella de su SteamID; vacío = sos líder o estás solo)
#   q4d_ch = el canal secreto de ntfy.sh de tu grupo (el del líder; si sos líder, el tuyo, nuevo cada vez
#            que abrís la app). Solo sirve para que el aviso de Unirme llegue a veces un poco antes.
# Sin servidor propio: si ntfy.sh se cae, el grupo y el aviso de Unirme siguen andando por Steam.
function New-GroupChannel {
    $b = New-Object byte[] 16
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
    return 'q4d-' + (($b | ForEach-Object { $_.ToString('x2') }) -join '')
}
$script:myChannel = New-GroupChannel
$script:groupChannel = ''   # el canal del líder, donde escucho sus avisos (si sigo a alguien)
$script:rpSent = @{}        # lo último que el vigía escribió en mi estado de Steam
function Update-MyPresence {
    if (-not $script:me -or $Screenshot -or $env:L4D2_TEST_NOGROUP) { return }
    $want = [ordered]@{
        q4d_f  = $(if ($script:groupLeader) { Get-SidHash $script:groupLeader } else { '' })
        q4d_ch = $(if ($script:groupLeader) { $script:groupChannel } else { $script:myChannel })
    }
    foreach ($k in $want.Keys) {
        if ($script:rpSent.ContainsKey($k) -and $script:rpSent[$k] -ceq $want[$k]) { continue }
        if (Send-WatcherCommand "RPK $k $($want[$k])") { $script:rpSent[$k] = $want[$k] }
    }
}

# Los datos de tus amigos + el mío al día (el mío puede no haberles llegado todavía)
function Get-MyPartyMap {
    $map = @{}
    foreach ($k in $script:partyMap.Keys) { $map[$k] = $script:partyMap[$k] }
    if ($script:me) { $map[(Get-SidHash $script:me)] = $(if ($script:groupLeader) { Get-SidHash $script:groupLeader } else { '' }) }
    return $map
}

function Update-FollowButtons {
    $inGroup = [bool]$script:groupLeader
    $btnPause.Visible = $inGroup; $btnLeave.Visible = $inGroup
    $btnPause.Text = if ($script:followPaused) { Get-UiText (L "Reanudar") } else { Get-UiText (L "Pausar") }
    $btnPause.BackColor = if ($script:followPaused) { $C.Accent } else { $C.CardHi }
    $tips.SetToolTip($btnPause, $(if ($script:followPaused) { (L "El seguimiento está en pausa: tocá para que te vuelva a llevar con el líder.") } else { (L "Dejar de seguir al líder un rato (seguís en el grupo).") }))
}

function Set-GroupLeader([string]$sid) {
    if ($sid -eq $script:me) { $sid = '' }
    $script:groupLeader = $sid
    $script:followPaused = $false
    # Destino nuevo: olvidar a dónde te había llevado
    $script:followLobby = ''; $script:joinedServer = ''; $script:pendingAction = ''; $script:leaderState = ''; $script:leaderLobby = ''
    $script:groupKey = $null
    Write-AppLog "Grupo: sigo a $(if ($sid) { $sid } else { 'nadie (soy líder o estoy solo)' })"
    Set-GroupChannel ''   # el del líder nuevo llega con su estado de Steam
    if ($script:steamNow) { Update-PartyFromSteam $script:steamNow }
    Update-MyPresence
    Update-Group
    Update-FollowButtons
}

# "Unirse a un amigo": entrás a su grupo. Si es tu amigo, seguís directo al líder (Steam te dice dónde
# está); si no, seguís al amigo, que a su vez sigue al líder.
function Join-Friend([string]$fid) {
    if (-not $fid -or -not $script:me) { return }
    $map = Get-MyPartyMap
    $myRoot = Get-PartyRoot (Get-SidHash $script:me) $map
    $root = Get-PartyRoot (Get-SidHash $fid) $map
    if ($root -eq $myRoot) { $status.Text = ((L "{0} ya está en tu grupo.") -f $(Get-FriendName $fid)); return }
    $target = $fid
    $rootFr = $script:friendByHash[$root]
    if ($rootFr -and [string]$rootFr.SteamId -ne $script:me) { $target = [string]$rootFr.SteamId }
    Set-GroupLeader $target
    $leaderName = if ($rootFr) { $rootFr.Name } else { Get-FriendName $fid }
    Write-AppLog "Me uní al grupo de $leaderName (elegí a $fid, sigo a $target)"
    [System.Media.SystemSounds]::Asterisk.Play()
    $status.Text = ((L "Te uniste al grupo de {0}. Te llevo a donde vaya.") -f $leaderName)
    Invoke-FollowCheck
}

function Exit-Group {
    Set-GroupLeader ''
    $status.Text = (L "Saliste del grupo.")
}

function Set-FollowPaused([bool]$paused) {
    if (-not $script:groupLeader) { return }
    $script:followPaused = $paused; $script:pendingAction = ''
    Write-AppLog "Seguimiento $(if ($paused) { 'PAUSADO' } else { 'reanudado' })"
    Update-FollowButtons
    $script:groupKey = $null; Update-Group
    $status.Text = if ($paused) { (L "Seguimiento en pausa. 'Reanudar' lo vuelve a activar.") } else { ((L "Seguimiento activado: te llevo con {0}.") -f $(Get-FriendName $script:groupLeader)) }
    if (-not $paused) { Invoke-FollowCheck }
}

function New-AvatarImage([string]$name) {
    # Placeholder con la inicial mientras llega el avatar (o si el perfil no lo muestra)
    $bmp = New-Object Drawing.Bitmap(28, 28)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.Clear($C.CardHi)
    $sf = New-Object Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString(([string]$name).Substring(0, [math]::Min(1, ([string]$name).Length)).ToUpper(), $F.Btn, (New-Object Drawing.SolidBrush($C.Text)), (New-Object Drawing.RectangleF(0, 0, 28, 28)), $sf)
    $g.Dispose()
    return $bmp
}

# Pide los avatares que falten y vuelve a dibujar lo que haga falta
function Request-Avatars([string[]]$sids, [scriptblock]$then) {
    $missing = @($sids | Where-Object { $_ -and -not $script:avatars[$_] -and -not $script:avatarTried[$_] })
    if (-not $missing.Count -or $Screenshot) { return }
    foreach ($s in $missing) { $script:avatarTried[$s] = $true }
    Start-Async 'avatars' { param($sids) Get-SteamAvatars $sids } @(, [string[]]$missing) {
        param($res, $err)
        $map = Get-First $res
        if (-not $map) { return }
        foreach ($k in @($map.Keys)) {
            try { $script:avatars[$k] = [Drawing.Image]::FromStream((New-Object IO.MemoryStream(, [byte[]]$map[$k]))) } catch {}
        }
        Show-Group
    }
}

function Show-Group {
    $old = @($groupMembers.Controls); $groupMembers.Controls.Clear(); foreach ($ctl in $old) { $ctl.Dispose() }   # ojo: $c pisaria $C (colores)
    foreach ($m in $script:groupData) {
        $item = New-Object Windows.Forms.FlowLayoutPanel
        $item.AutoSize = $true; $item.WrapContents = $false
        $item.BackColor = if ($m.Leader) { RGB 58 44 30 } else { $C.Card }
        $item.Padding = New-Object Windows.Forms.Padding(3, 3, 10, 3); $item.Margin = New-Object Windows.Forms.Padding(0, 0, 6, 0)
        $pic = New-Object Windows.Forms.PictureBox
        $pic.Size = New-Object Drawing.Size(28, 28); $pic.SizeMode = 'Zoom'; $pic.Margin = New-Object Windows.Forms.Padding(0)
        $pic.Image = if ($m.Sid -and $script:avatars[$m.Sid]) { $script:avatars[$m.Sid] } else { New-AvatarImage $m.Name }
        $item.Controls.Add($pic)
        if ($m.Leader) {
            $crown = New-Text (Get-UiText (L "Líder")) $F.Chip $C.Amber
            $crown.Margin = New-Object Windows.Forms.Padding(6, 8, 0, 0)
            $item.Controls.Add($crown)
            $tips.SetToolTip($item, (L "Líder del grupo: los demás lo siguen a su server o sala"))
        }
        $lbl = New-Text $m.Name $F.Body $(if ($m.Leader) { $C.Amber } else { $C.Text })
        $lbl.Margin = New-Object Windows.Forms.Padding(6, 6, 0, 0)
        $item.Controls.Add($lbl)
        $groupMembers.Controls.Add($item)
    }
    Request-Avatars @($script:groupData | ForEach-Object { $_.Sid }) $null
    if (Get-Command Update-Where -ErrorAction SilentlyContinue) { Update-Where }
}

# Arma el grupo con los avisos de todas las apps: el líder es el final de la cadena de "a quién sigo"
function Update-Group {
    if (-not $script:me) { return }
    $map = Get-MyPartyMap
    $myHash = Get-SidHash $script:me
    $root = Get-PartyRoot $myHash $map
    $hashes = @($map.Keys | Where-Object { (Get-PartyRoot $_ $map) -eq $root })
    if ($hashes -notcontains $root) { $hashes += $root }   # el líder puede no tener la app abierta
    $members = New-Object System.Collections.ArrayList
    $unknown = 0
    foreach ($h in (@($root) + @($hashes | Where-Object { $_ -ne $root }))) {
        $isLeader = $h -eq $root
        if ($h -eq $myHash) { [void]$members.Add([pscustomobject]@{ Sid = $script:me; Name = (L "Vos"); Leader = $isLeader }); continue }
        $fr = $script:friendByHash[$h]
        if ($fr) { [void]$members.Add([pscustomobject]@{ Sid = [string]$fr.SteamId; Name = $fr.Name; Leader = $isLeader }) }
        elseif ($isLeader) { [void]$members.Add([pscustomobject]@{ Sid = ''; Name = (L "Líder"); Leader = $true }) }
        else { $unknown++ }
    }
    if ($unknown) { [void]$members.Add([pscustomobject]@{ Sid = ''; Name = "+$unknown"; Leader = $false }) }
    $n = $members.Count - [int][bool]$unknown + $unknown
    $leaderName = $members[0].Name
    if ($n -le 1) { $members[0].Leader = $false }   # solo: no hay a quién liderar

    # Quién es nuevo de verdad: no estuvo en el grupo en los últimos 30 min (si alguien sale y vuelve
    # enseguida, por ejemplo al reiniciar la app, no suena de nuevo)
    $nowT = Get-Date
    $fresh = @($hashes | Where-Object { $_ -ne $myHash -and (-not $script:seenInGroup.ContainsKey($_) -or ($nowT - $script:seenInGroup[$_]).TotalMinutes -gt 30) })
    foreach ($h in $hashes) { $script:seenInGroup[$h] = $nowT }
    $hint = if ($n -le 1) { if (-not $script:watch -and -not $Screenshot) { (L "Abrí L4D2 para ver a tu grupo.") } else { (L "Jugás solo por ahora.") } }
    elseif ($root -eq $myHash) { (L "Sos el líder: te siguen a donde vayas.") }
    elseif ($script:followPaused) { (L "Seguimiento en pausa.") }
    else { ((L "Te llevo a donde vaya {0}.") -f $leaderName) }
    $key = (($members | ForEach-Object { "$($_.Sid):$($_.Name):$($_.Leader)" }) -join ',') + "|$hint"
    if ($key -ne $script:groupKey) {
        $script:groupKey = $key
        $script:groupData = @($members)
        Show-Group
        $groupHint.Text = $hint
    }
    if ($n -ne $script:groupCount) {
        $old = $script:groupCount
        $script:groupCount = $n
        Write-AppLog "Grupo: ahora son $n (líder: $leaderName)"
        $numParty.Value = [math]::Min(4, [math]::Max(1, $n))
        Update-PartyLabel
        if ($old -gt 0 -and $n -gt $old -and $script:groupLoaded) {
            # Sonido solo si se sumó alguien nuevo y no estás jugando (con el juego adelante no se sabe de dónde viene)
            $gameFrontNow = $false; try { $gameFrontNow = [GameFocus]::IsFront() } catch {}
            if ($fresh.Count -and -not $gameFrontNow) { [System.Media.SystemSounds]::Asterisk.Play() }
            $status.Text = ((L "Se sumó alguien al grupo: ahora son {0}.") -f $n)
        }
        elseif ($old -gt 0 -and $n -lt $old) { $status.Text = ((L "Alguien salió del grupo: ahora son {0}.") -f $n) }
        if ($n -gt 4) { $status.Text = ((L "El grupo tiene {0} jugadores: en versus entran hasta 4 por equipo.") -f $n) }
    }
}

# ntfy.sh es gratis pero limita los pedidos por conexión (y si se pasan, bloquea la IP por un rato).
# Ahora solo se usa para el aviso de Unirme, así que casi no hay pedidos; igual, si falla se espera.
$script:ntfyPauseUntil = [datetime]::MinValue
function Test-NtfyPaused { return (Get-Date) -lt $script:ntfyPauseUntil }
function Set-NtfyError([string]$err) {
    if (Test-NtfyPaused) { return }
    $mins = if ($err -match '429') { 10 } else { 3 }
    $script:ntfyPauseUntil = (Get-Date).AddMinutes($mins)
    Write-AppLog "ntfy.sh falló ($err): no lo uso por $mins min (los avisos siguen llegando por Steam)."
}
# El que sigue a alguien deja UNA conexión abierta con el canal secreto del líder: su aviso de Unirme llega
# al instante. Si se corta, se reconecta esperando cada vez un poco más.
$script:groupStream = $null
$script:streamFails = 0
$script:groupLoaded = $false
function Start-GroupStream {
    if (-not $script:me -or $Screenshot -or $env:L4D2_TEST_NOGROUP -or $script:groupStream -or -not $script:groupChannel) { return }
    $script:groupStream = [L4dLines]::FromUrl("https://ntfy.sh/$($script:groupChannel)/json", 100000, $form,
        [Action[string]] { param($line) Receive-GroupLine $line },
        [Action[string]] { param($err) Stop-GroupStream $err })
}
# Cambió el canal del líder (o dejaste de seguir a alguien): cerrar la conexión vieja y abrir la nueva
function Set-GroupChannel([string]$ch) {
    if ($ch -ceq $script:groupChannel) { return }
    $script:groupChannel = $ch
    $reconnectTimer.Stop(); $script:streamFails = 0
    if ($script:groupStream) { $script:groupStream.Stop(); $script:groupStream = $null }
    Update-MyPresence   # los que te siguen a vos escuchan el mismo canal
    if ($ch) { Start-GroupStream }
}
function Receive-GroupLine([string]$line) {
    try { $m = $line | ConvertFrom-Json } catch { return }
    if ($m.event -eq 'open') { Write-AppLog "Grupo: conectado al canal de tu líder en ntfy.sh (avisos al instante)."; $script:streamFails = 0; return }
    if ($m.event -ne 'message') { return }
    try { $d = [string]$m.message | ConvertFrom-Json } catch { return }
    $h = "$($d.h)"
    if ($h -notmatch '^[0-9a-f]{16}$') { return }
    # El líder tocó Unirme: ir ya (solo avisos recientes)
    if ($d.go -and ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - [long]$m.time) -le 20) { Receive-GoSignal 'ntfy' $h ([string]$d.go) ([long]$d.t) ([string]$m.id) }
    # Se fue alguien del server del líder (lo vio en la consola de su juego)
    if ($d.free -and ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - [long]$m.time) -le 20) { Receive-SlotFreeSignal $h ([string]$d.free) ([long]$d.t) }
}
# El aviso del líder llega por dos caminos (ntfy y Steam). Se va con el primero y se anota cuánto tardó
# cada uno. La diferencia entre los dos no depende de que los relojes de las PCs coincidan.
$script:goRace = @{}
function Receive-GoSignal([string]$via, [string]$h, [string]$go, [long]$sent, [string]$id) {
    # Solo interesan los avisos de a quien seguís (o de quien encabeza tu grupo); los de otros se ignoran
    if (-not $script:groupLeader) { return }
    $lh = Get-SidHash $script:groupLeader
    $root = try { Get-PartyRoot $lh $script:partyMap } catch { '' }
    if ($h -ne $lh -and $h -ne $root) { return }
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    foreach ($k in @($script:goRace.Keys)) { if ($now - $script:goRace[$k].At -gt 300000) { $script:goRace.Remove($k) } }
    $who = if ($h -eq $lh) { Get-FriendName $script:groupLeader } else { 'el que encabeza tu grupo' }
    $delay = if ($sent) { "$($now - $sent) ms desde el clic" } else { 'sin hora (versión vieja)' }
    $key = "$h|$go|$sent"
    $r = $script:goRace[$key]
    if ($r) {
        Write-AppLog ("Carrera del aviso: $via llegó $($now - $r.At) ms DESPUÉS que $($r.First) ($delay). [$who, $go]")
        return
    }
    $script:goRace[$key] = @{ First = $via; At = $now }
    Write-AppLog ("Carrera del aviso: $via llegó PRIMERO ($delay). [$who, $go]")
    Invoke-LeaderGo $h $go $id
}
# Aviso "voy para allá" del líder (o de quien encabeza la cadena del grupo). Solo se aceptan destinos con
# forma de sala (número) o de server (ip:puerto): nada más que eso se le puede mandar al juego.
$script:goDone = @{}
$script:goTarget = ''; $script:goUntil = [datetime]::MinValue
function Invoke-LeaderGo([string]$h, [string]$go, [string]$id) {
    if (-not (Test-Following) -or ($id -and $script:goDone[$id])) { return }
    $lh = Get-SidHash $script:groupLeader
    $root = try { Get-PartyRoot $lh $script:partyMap } catch { '' }
    if ($h -ne $lh -and $h -ne $root) { return }
    if ($id) { $script:goDone[$id] = $true }
    $kind, $target = $go -split ':', 2
    $mine = if ($script:steamNow) { $script:steamNow.me } else { $null }
    $who = Get-FriendName $script:groupLeader
    if ($kind -eq 'lobby' -and $target -match '^\d{1,20}$') {
        if ($mine -and [string]$mine.lobby -eq $target) { return }
        Write-AppLog "Aviso al instante del líder: sala $target"
        $script:pendingAction = ''; $confirmTimer.Stop()
        $script:followLobby = $target; $script:joinedServer = ''
        $script:goTarget = $target; $script:goUntil = (Get-Date).AddSeconds(10)
        Invoke-FollowCommand "steam://joinlobby/550/$target"
    } elseif ($kind -eq 'connect' -and $target -match '^\d{1,3}(\.\d{1,3}){3}:\d{1,5}$') {
        if ($mine -and [string]$mine.server -eq $target) { return }
        Write-AppLog "Aviso al instante del líder: server $target"
        $script:pendingAction = ''; $confirmTimer.Stop()
        $script:joinedServer = $target
        $script:goTarget = $target; $script:goUntil = (Get-Date).AddSeconds(10)
        Invoke-FollowCommand "steam://connect/$target"
    } else { return }
    $status.Text = ((L "{0} eligió una partida: te llevo ya.") -f $who)
}
# Arma el grupo con el estado de Steam de tus amigos que están en L4D2 (lo pasa el vigía). Solo figuran
# los que tienen la app abierta: esos escriben q4d_ch (y q4d_f si siguen a alguien).
function Update-PartyFromSteam($now) {
    $map = @{}
    foreach ($fr in @($now.friends)) {
        $f = [string]$fr.f; $ch = [string]$fr.ch
        if ($f -and $f -notmatch '^[0-9a-f]{16}$') { continue }
        if (-not $f -and -not $ch) { continue }
        $map[(Get-SidHash ([string]$fr.id))] = $f
    }
    $script:partyMap = $map
    # El canal de ntfy donde escuchar: el que publica a quien sigo (si sigue a otro, es el de ese líder).
    # Si ahora no lo veo (cerró el juego un momento), me quedo con el que tenía.
    if ($script:groupLeader) {
        $lf = @($now.friends) | Where-Object { [string]$_.id -eq $script:groupLeader } | Select-Object -First 1
        if ($lf -and [string]$lf.ch -cmatch '^q4d-[0-9a-f]{32}$') { Set-GroupChannel ([string]$lf.ch) }
    }
}
function Stop-GroupStream([string]$err) {
    $script:groupStream = $null
    $script:streamFails++
    $wait = if ($err -match '429') { 600 } else { @(2, 5, 15, 30, 60)[[math]::Min(4, $script:streamFails - 1)] }
    Write-AppLog "Grupo: se cortó la conexión con ntfy.sh ($err). Reconecto en $wait s (los avisos siguen llegando por Steam)."
    $reconnectTimer.Interval = $wait * 1000
    $reconnectTimer.Start()
}
$reconnectTimer = New-Object Windows.Forms.Timer
$reconnectTimer.add_Tick({ $this.Stop(); Start-GroupStream })

function Get-UnixNow { return [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

function Update-FriendList([switch]$Quiet) {
    if (-not $script:me) { $script:me = Get-MySteamId }
    if (-not $script:me) { if (-not $Quiet) { $status.Text = (L "No encuentro tu cuenta de Steam: abrí Steam.") }; return }
    # Nombres de tus amigos (config local de Steam, sin internet). Quién está jugando lo dice el vigía.
    Start-Async 'friends' {
        param($me)
        $everyone = @(Get-LocalFriends $me)   # incluye tu propia cuenta
        , @($everyone | ForEach-Object { [pscustomobject]@{ SteamId = $_.SteamId; Name = $_.Name; Hash = (Get-SidHash $_.SteamId) } })
    } @($script:me) {
        param($res, $err)
        if ($err) { Write-AppLog "No pude cargar la lista de amigos: $err"; return }
        $all = @($res | ForEach-Object { $_ })
        $byHash = @{}; $names = @{}
        foreach ($fr in $all) { $byHash[$fr.Hash] = $fr; $names[[string]$fr.SteamId] = [string]$fr.Name }   # ojo: $f pisaria $F (fuentes)
        $script:friendByHash = $byHash; $script:friendNameById = $names
        if ($names[[string]$script:me]) { $script:myName = $names[[string]$script:me] }   # para reconocerte en la lista de jugadores de un server
        $script:groupKey = ''; Update-Group   # ahora con nombres
    }
}

# Amigos que están en L4D2 ahora (según el vigía)
function Get-PlayingFriends { if ($script:steamNow) { return @($script:steamNow.friends) } return @() }

# Menú "Unirse a un amigo": los que están jugando L4D2 (lo dice tu Steam, con el juego abierto) y los que
# tienen la app abierta. Al lado, dónde están y en qué grupo.
function Show-FriendsMenu {
    $menuFriends.Items.Clear()
    $map = Get-MyPartyMap
    $myHash = if ($script:me) { Get-SidHash $script:me } else { '' }
    $myRoot = if ($myHash) { Get-PartyRoot $myHash $map } else { '' }
    $rows = @{}
    foreach ($p in (Get-PlayingFriends)) {
        $id = [string]$p.id
        $where = if ($p.server) { (L "jugando en un server") } elseif ($p.lobby) { (L "en una sala de espera") } else { (L "en el menú de L4D2") }
        $rows[$id] = [pscustomobject]@{ Sid = $id; Name = (Get-FriendName $id); Where = $where; Order = 0 }
    }
    foreach ($h in $map.Keys) {
        if ($h -eq $myHash) { continue }
        $fr = $script:friendByHash[$h]
        if (-not $fr -or $rows.ContainsKey([string]$fr.SteamId)) { continue }
        $rows[[string]$fr.SteamId] = [pscustomobject]@{ Sid = [string]$fr.SteamId; Name = $fr.Name; Where = (L "con la app abierta"); Order = 1 }
    }
    $sorted = @($rows.Values | Sort-Object Order, Name)
    if (-not $sorted.Count) {
        $it = $menuFriends.Items.Add((L "Ningún amigo con L4D2 o la app abierta ahora"))
        $it.Enabled = $false
    }
    foreach ($r in $sorted) {
        $h = Get-SidHash $r.Sid
        $root = Get-PartyRoot $h $map
        $extra = if ($myRoot -and $root -eq $myRoot) { (L "   ·   en tu grupo") }
        elseif ($root -ne $h) { $ln = if ($script:friendByHash[$root]) { $script:friendByHash[$root].Name } else { 'otro' }; ((L "   ·   grupo de {0}") -f $ln) }
        else { '' }
        $it = New-Object Windows.Forms.ToolStripMenuItem("$($r.Name)   —   $($r.Where)$extra")
        $it.Tag = $r.Sid
        $it.Image = if ($script:avatars[$r.Sid]) { $script:avatars[$r.Sid] } else { New-AvatarImage $r.Name }
        if ($myRoot -and $root -eq $myRoot) { $it.Enabled = $false }
        $it.add_Click({ Join-Friend ([string]$this.Tag) })
        [void]$menuFriends.Items.Add($it)
    }
    if (-not $script:steamNow) {
        [void]$menuFriends.Items.Add((New-Object Windows.Forms.ToolStripSeparator))
        $note = $menuFriends.Items.Add((L "Abrí L4D2 para ver también quién está jugando"))
        $note.Enabled = $false
    }
    $menuFriends.Show($btnJoinFriend, 0, $btnJoinFriend.Height)
    Request-Avatars @($sorted | ForEach-Object { $_.Sid }) $null
}

# Nombres de amigos: se releen cuando Steam cambia su archivo de config (Windows avisa), no cada tanto
$friendsDebounce = New-Object Windows.Forms.Timer
$friendsDebounce.Interval = 3000   # Steam escribe el archivo varias veces seguidas
$friendsDebounce.add_Tick({ $this.Stop(); Update-FriendList -Quiet })
$script:friendsWatcher = $null
function Start-FriendsWatcher {
    if ($Screenshot -or $script:friendsWatcher -or -not $script:me) { return }
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { return }
    $dir = Join-Path $steam "userdata\$([int64]$script:me - 76561197960265728)\config"
    if (-not (Test-Path $dir)) { return }
    try {
        $fsw = New-Object IO.FileSystemWatcher($dir, 'localconfig.vdf')
        $fsw.NotifyFilter = [IO.NotifyFilters]'LastWrite, Size, FileName'
        $fsw.SynchronizingObject = $form   # el aviso llega en el hilo de la ventana
        $onChange = { $friendsDebounce.Stop(); $friendsDebounce.Start() }
        $fsw.add_Changed($onChange); $fsw.add_Created($onChange); $fsw.add_Renamed($onChange)
        $fsw.EnableRaisingEvents = $true
        $script:friendsWatcher = $fsw
    } catch { Write-AppLog "No pude vigilar la lista de amigos: $($_.Exception.Message)" }
}

# ---------------- vigía de Steam ----------------
# Mientras L4D2 está abierto corre lobbies.ps1 -Watch: Steam le avisa al instante cuando vos o un amigo
# cambian de server o sala, y la app reacciona a cada aviso. No usa internet ni API key, y no hace falta
# que el otro tenga la app abierta.
$script:watch = $null
$script:steamNow = $null
$script:watchFails = 0
function Start-Watcher {
    try {
        $h = Start-LobbyHelper $here ("-Watch -ParentPid $PID") -Stream -Stdin
        $script:watch = @{ Proc = $h.Proc; Started = Get-Date }
        $script:rpGoSeen = @{}
        $script:rpSent = @{}
        Update-MyPresence   # que tus amigos vean que tenés la app abierta y a quién seguís
        $script:watch.Reader = [L4dLines]::FromReader($h.Proc.StandardOutput, $form,
            [Action[string]] { param($line) Receive-WatchLine $line },
            [Action[string]] { param($err) Stop-Watcher })
        $gameTimer.Stop()
        Write-AppLog 'Vigía de Steam iniciado (L4D2 abierto).'
    } catch {
        $script:watchFails++
        $gameTimer.Interval = [math]::Min(120000, 10000 * $script:watchFails)
        Write-AppLog "No pude iniciar el vigía de Steam: $($_.Exception.Message)"
    }
}
# ---------------- servers donde estuviste hace poco ----------------
# Dos fuentes: el historial de Steam (anota cada server al que entrás, con la hora; sirve aunque la app
# haya estado cerrada) y lo que ve la app mientras jugás (la hora en que saliste), guardado en
# recientes.json. Se usa la más nueva. Se marcan las últimas 3 horas.
$recentFile = Join-Path $here 'recientes.json'
$script:recentLeft = @{}
try { if (Test-Path $recentFile) { $recentJson = Get-Content $recentFile -Raw | ConvertFrom-Json; foreach ($recentProp in $recentJson.PSObject.Properties) { $script:recentLeft[$recentProp.Name] = [long]$recentProp.Value } } } catch {}
$script:recentHist = @{}; $script:recentHistRead = [datetime]::MinValue
function Save-RecentLeave([string]$addr) {
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $script:recentLeft[$addr] = $now
    foreach ($k in @($script:recentLeft.Keys)) { if ($now - $script:recentLeft[$k] -gt 86400) { $script:recentLeft.Remove($k) } }   # se guarda 1 día
    if ($Screenshot -or $env:L4D2_TEST_NOGROUP) { return }
    try { [IO.File]::WriteAllText($recentFile, ($script:recentLeft | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding($false))) } catch {}
}
# Historial de Steam: "ip:puerto" -> hora (unix) en que entraste. Se relee como mucho cada 30 s.
function Update-RecentHistory {
    if (((Get-Date) - $script:recentHistRead).TotalSeconds -lt 30) { return }
    $script:recentHistRead = Get-Date
    try {
        $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
        if (-not $steam -or -not $script:me) { return }
        $file = Join-Path $steam "userdata\$([int64]$script:me - 76561197960265728)\7\remote\serverbrowser_hist.vdf"
        if (-not (Test-Path $file)) { return }
        $h = @{}
        foreach ($m in [regex]::Matches([IO.File]::ReadAllText($file), '"address"\s+"([^"]+)"\s+"LastPlayed"\s+"(\d+)"')) {
            $a = $m.Groups[1].Value; $t = [long]$m.Groups[2].Value
            if (-not $h.ContainsKey($a) -or $t -gt $h[$a]) { $h[$a] = $t }
        }
        $script:recentHist = $h
    } catch {}
}
# $null si no estuviste en las últimas 3 h; si no, el texto de la etiqueta y hace cuántos minutos
function Get-RecentAgo([string]$addr) {
    if ($script:steamNow -and [string]$script:steamNow.me.server -eq $addr) { return [pscustomobject]@{ Text = (L "ESTÁS ACÁ"); Minutes = 0 } }
    Update-RecentHistory
    $t = [math]::Max([long]$script:recentLeft[$addr], [long]$script:recentHist[$addr])
    if ($t -le 0) { return $null }
    $min = [math]::Floor(([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - $t) / 60)
    if ($min -lt 0 -or $min -ge 180) { return $null }
    $txt = if ($min -lt 1) { (L "ESTUVISTE RECIÉN") } elseif ($min -lt 60) { ((L "ESTUVISTE HACE {0} MIN") -f $min) } else { ((L "ESTUVISTE HACE {0} H") -f $([math]::Floor($min / 60))) }
    return [pscustomobject]@{ Text = $txt; Minutes = $min }
}

# Órdenes al vigía (escribir tu estado de Steam). $false si el vigía no está corriendo (juego cerrado).
function Send-WatcherCommand([string]$cmd) {
    $w = $script:watch
    if (-not $w -or $w.Proc.HasExited) { return $false }
    try { $w.Proc.StandardInput.WriteLine($cmd); $w.Proc.StandardInput.Flush(); return $true } catch { return $false }
}
# Avisos "voy para allá" que tus amigos dejaron en su estado de Steam. Solo cuenta uno que CAMBIA mientras
# mirás: el que ya estaba al abrir el juego es viejo.
$script:rpGoSeen = @{}
function Receive-SteamGo($now) {
    foreach ($f in @($now.friends)) {
        $id = [string]$f.id; $v = [string]$f.go
        $known = $script:rpGoSeen.ContainsKey($id)
        $prev = $script:rpGoSeen[$id]; $script:rpGoSeen[$id] = $v
        if (-not $known -or -not $v -or $v -eq $prev) { continue }
        if ($v -notmatch '^((?:lobby:\d{1,20})|(?:connect:\d{1,3}(?:\.\d{1,3}){3}:\d{1,5}))\|(\d{10,15})$') { continue }
        $go = $Matches[1]; $sent = [long]$Matches[2]
        if ([math]::Abs([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() - $sent) -gt 60000) { Write-AppLog "Aviso por Steam muy viejo o con el reloj corrido, lo ignoro: $v"; continue }
        Receive-GoSignal 'Steam' (Get-SidHash $id) $go $sent "rp:$v"
    }
}
function Receive-WatchLine([string]$line) {
    if ($line -like 'ERROR:*') { Write-AppLog "Vigía de Steam: $line"; return }
    if ($line -like 'RPSET:*') { if ($line -notlike 'RPSET:ok:*') { Write-AppLog "Steam no aceptó el dato: $($line -replace 'q4d-[0-9a-f]{32}', 'q4d-…')" }; return }
    if (-not $line.StartsWith('{')) { return }
    try { $now = $line | ConvertFrom-Json } catch { return }
    Receive-SteamGo $now
    $before = $script:steamNow
    $script:steamNow = $now
    Update-PartyFromSteam $now
    Update-Group
    $script:groupLoaded = $true
    # Saliste de un server: anotar cuándo (para la etiqueta "ESTUVISTE HACE ...")
    $prevSrv = if ($before) { [string]$before.me.server } else { '' }
    if ($prevSrv -and $prevSrv -ne [string]$now.me.server) { Save-RecentLeave $prevSrv }
    # Saliste de una partida o sala (volviste al menú): buen momento para tener la lista al día
    if ($before -and "$($before.me.server)$($before.me.lobby)" -and -not "$($now.me.server)$($now.me.lobby)") { Invoke-AutoRefresh 'saliste de la partida' 0 }
    Invoke-FollowCheck
    Update-Where
}
function Stop-Watcher {
    $w = $script:watch
    $script:watch = $null; $script:steamNow = $null
    if ($w -and ((Get-Date) - $w.Started).TotalSeconds -lt 15) { $script:watchFails++ } else { $script:watchFails = 0 }
    $gameTimer.Interval = if ($script:watchFails) { [math]::Min(120000, 10000 * $script:watchFails) } else { 3000 }
    $gameTimer.Start()
    Write-AppLog 'Vigía de Steam terminado.'
    # Sin el juego abierto Steam no pasa el estado de tus amigos: el grupo se ve de nuevo al abrirlo
    # (seguís en el grupo igual: a quién seguís queda guardado).
    $script:partyMap = @{}; $script:groupLoaded = $false; $script:groupCount = 0   # sin "alguien salió del grupo"
    Set-GroupChannel ''
    Update-Group
    Update-Where
}
# Lo único que se sigue mirando cada tanto: si abriste el juego (mirar la lista de procesos no cuesta nada;
# el aviso de Windows para esto pide permisos de administrador). Con el juego abierto queda apagado.
$gameTimer = New-Object Windows.Forms.Timer
$gameTimer.Interval = 3000
$gameTimer.add_Tick({
        if ($Screenshot -or $script:watch) { return }
        if (Get-Process left4dead2 -ErrorAction SilentlyContinue) { Start-Watcher }
    })
$gameTimer.Start()

# ---------------- dónde están ----------------
# Debajo de "Tu grupo", una tarjeta por cada lugar donde hay alguien del grupo (vos incluido): imagen del
# mapa, campaña y capítulo, server o sala, si es pública o de solo amigos, quiénes están ahí y cuántos
# lugares quedan. Se arma con lo que avisa el vigía de Steam (al instante) y, para los servers, con una
# consulta directa al server (mapa y jugadores) cada 15 s mientras haya alguien adentro.
$script:whereInfo = @{}      # "ip:puerto" -> respuesta del server (Name, Map, Players, MaxPlayers, Ping)
$script:whereKey = $null
$script:whereAddrs = ''
$whereApply = New-Object Windows.Forms.Timer
$whereApply.Interval = 200
$whereApply.add_Tick({ $this.Stop(); Show-Where })
function Update-Where { $whereApply.Stop(); $whereApply.Start() }
$whereTimer = New-Object Windows.Forms.Timer
$whereTimer.Interval = 15000
$whereTimer.add_Tick({ Request-WhereInfo })
$wherePanel.add_Resize({ if ($wherePanel.Visible) { Update-Where } })

function Get-WhereData {
    $now = $script:steamNow
    if (-not $now -or -not $script:me) { return $null }
    $members = @($script:groupData | Where-Object { $_.Sid })
    if (-not @($members | Where-Object { $_.Sid -eq $script:me }).Count) { $members = @([pscustomobject]@{ Sid = $script:me; Name = (L "Vos"); Leader = $false }) + $members }
    $locs = [ordered]@{}
    $others = New-Object Collections.ArrayList
    foreach ($m in $members) {
        $st = if ($m.Sid -eq $script:me) { $now.me } else { @($now.friends | Where-Object { [string]$_.id -eq $m.Sid }) | Select-Object -First 1 }
        if (-not $st) { [void]$others.Add(((L "{0}: no está jugando L4D2") -f $($m.Name))); continue }
        $srv = [string]$st.server; $lob = [string]$st.lobby
        if (-not $srv -and -not $lob) { [void]$others.Add(((L "{0}: en el menú del juego") -f $($m.Name))); continue }
        $key = if ($srv) { "s:$srv" } else { "l:$lob" }
        if (-not $locs.Contains($key)) { $locs[$key] = [pscustomobject]@{ Server = $srv; Lobby = $lob; Members = (New-Object Collections.ArrayList) } }
        if (-not $locs[$key].Lobby -and $lob) { $locs[$key].Lobby = $lob }
        [void]$locs[$key].Members.Add($m)
    }
    return [pscustomobject]@{ Locs = @($locs.Values); Others = @($others); Count = $members.Count }
}

# Lo que se muestra de un lugar, juntando la sala (Steam) y la respuesta del server
function Get-WhereCardData($loc) {
    $ld = $null
    if ($loc.Lobby -and $script:steamNow.lobbies) { $pr = $script:steamNow.lobbies.PSObject.Properties[$loc.Lobby]; if ($pr) { $ld = $pr.Value } }
    $info = if ($loc.Server) { $script:whereInfo[$loc.Server] } else { $null }
    $camp = ''; $ldTitle = ''; $ldMap = ''
    if ($ld) {
        $raw = [string]$ld.campaign
        $camp = if ($raw -match '^L4D2C(\d+)$' -and $campaigns.Contains("c$($Matches[1])")) { "c$($Matches[1])" } else { 'custom' }
        $chapter = [int]$ld.chapter; if ($chapter -le 0) { $chapter = 1 }
        $nm = if ($camp -ne 'custom') { $campaigns[$camp] } elseif ($ld.title -and -not ([string]$ld.title).StartsWith('#')) { [string]$ld.title } else { $raw }
        $ldTitle = ((L "{0}  ·  Capítulo {1}") -f $nm, $chapter)
        $ldMap = if ($camp -ne 'custom') { $camp } else { $raw.ToLower() }
    }
    $map = ''; $title = ''; $sub = ''
    if ($info -and $info.Map) {
        $map = [string]$info.Map; $title = Get-MapTitle $map
        if ($title -eq $map -and $ldTitle) { $title = $ldTitle }
        $sub = [string]$info.Name
    } elseif ($ldTitle) { $title = $ldTitle; $map = $ldMap }
    else { $title = if ($loc.Server) { (L "Entrando al server...") } else { (L "Sala de espera") } }
    if (-not $sub) { $sub = if ($loc.Server) { $loc.Server } else { (L "Sala de espera") } }
    $ws = if ($ld) { ConvertFrom-HexId ([string]$ld.ws) } else { '' }
    $isCustom = if ($ld) { $camp -eq 'custom' } elseif ($map) { (Get-CampaignKey $map) -eq 'custom' } else { $false }

    $chips = New-Object Collections.ArrayList
    $inGame = [bool]$loc.Server -or ($ld -and $ld.state -eq 'game')
    [void]$chips.Add(@($(if ($inGame) { (L "EN PARTIDA") } else { (L "EN LA SALA") }), $(if ($inGame) { $C.Green } else { $C.Blue }), $C.Bg))
    if ($ld) {
        switch ([string]$ld.access) {
            'public' { [void]$chips.Add(@((L "PÚBLICA"), $C.CardHi, $C.Dim)) }
            'friends' { [void]$chips.Add(@((L "SOLO AMIGOS"), $C.CardHi, $C.Orange)) }
            'private' { [void]$chips.Add(@((L "PRIVADA"), $C.CardHi, $C.Orange)) }
        }
    }
    $official = ($ld -and $ld.server -eq 'official') -or ($info -and ([string]$info.Name) -like 'Valve Left4Dead 2*')
    if ($official) { [void]$chips.Add(@((L "OFICIAL VALVE"), $C.CardHi, $C.Dim)) }
    if ($isCustom) { [void]$chips.Add(@((L "MAPA CUSTOM"), $C.CardHi, $C.Amber)) }

    $humans = 0; $max = 0
    if ($info -and $info.MaxPlayers) { $humans = [int]$info.Players; $max = [int]$info.MaxPlayers }
    elseif ($ld -and [int]$ld.slots) { $humans = [int]$ld.players; $max = [int]$ld.slots }
    $here = @($loc.Members | Where-Object { $_.Sid -eq $script:me }).Count -gt 0
    $link = if ($here) { '' } elseif ($loc.Lobby) { "steam://joinlobby/550/$($loc.Lobby)" } else { "steam://connect/$($loc.Server)" }
    $ping = if ($info -and $null -ne $info.Ping) { [int]$info.Ping } else { $null }
    return [pscustomobject]@{
        Title = $title; Sub = $sub; Map = $map; WorkshopId = $ws; Custom = $isCustom; Chips = @($chips)
        Members = @($loc.Members); Humans = $humans; Max = $max; Ping = $ping; Link = $link; Here = $here
    }
}

function New-WhereCard($d) {
    $W = Get-CardWidth; $H = 112
    # Distinta a las de la lista a simple vista: fondo cálido (como el del líder), marco verde si estás ahí o
    # ámbar si no, y las caras del grupo arriba de la imagen del mapa
    $bg = RGB 52 40 27
    $edge = if ($d.Here) { $C.Green } else { $C.Amber }
    $card = New-Object L4dCard
    $card.Size = New-Object Drawing.Size($W, $H); $card.BackColor = $bg
    $strip = New-Object Windows.Forms.Panel
    $strip.BackColor = $edge; $strip.Location = New-Object Drawing.Point(0, 0); $strip.Size = New-Object Drawing.Size(4, $H)

    $pic = New-Object Windows.Forms.PictureBox
    $pic.Location = New-Object Drawing.Point(4, 0); $pic.Size = New-Object Drawing.Size(200, $H); $pic.BackColor = $bg
    $img = $null
    if ($d.Map) {
        if ($d.Custom) {
            $id = if ($d.WorkshopId) { $d.WorkshopId } else { Get-CustomWorkshopId $script:customIx $d.Map }
            if ($id) { $img = Get-MapImage "ws_$id" }
            if (-not $img) { $img = Get-MapImage $d.Map }
            if (-not $img) { $img = Get-MapImage 'addon' }
        } else { $img = Get-MapImage $d.Map }
    }
    if ($img) { $pic.Image = Get-CardThumb $img 200 $H $bg }

    $x = 222; $rightW = 320; $midW = $W - $x - $rightW - 10
    $t = New-Text (Get-UiText (Convert-FinderText $d.Title)) $F.H $C.Text
    $t.Location = New-Object Drawing.Point($x, 8)
    $sub = New-Text $d.Sub $F.Body $C.Dim
    $sub.AutoSize = $false; $sub.AutoEllipsis = $true
    $sub.Location = New-Object Drawing.Point($x, 36); $sub.Size = New-Object Drawing.Size($midW, 20)
    $chips = New-Object Windows.Forms.FlowLayoutPanel
    $chips.BackColor = [Drawing.Color]::Transparent; $chips.WrapContents = $false
    $chips.Location = New-Object Drawing.Point($x, 58); $chips.Size = New-Object Drawing.Size($midW, 22)
    foreach ($ch in $d.Chips) { $chips.Controls.Add((New-Chip $ch[0] $ch[1] $ch[2])) }

    # Quiénes están acá: avatar y nombre (el líder en ámbar)
    $who = New-Object Windows.Forms.FlowLayoutPanel
    $who.BackColor = [Drawing.Color]::Transparent; $who.WrapContents = $false
    $who.Location = New-Object Drawing.Point($x, 84); $who.Size = New-Object Drawing.Size($midW, 24)
    foreach ($m in $d.Members) {
        $av = New-Object Windows.Forms.PictureBox
        $av.Size = New-Object Drawing.Size(20, 20); $av.SizeMode = 'Zoom'; $av.Margin = New-Object Windows.Forms.Padding(0, 1, 0, 0)
        $av.Image = if ($script:avatars[$m.Sid]) { $script:avatars[$m.Sid] } else { New-AvatarImage $m.Name }
        $nm = New-Text $m.Name $F.Small $(if ($m.Leader) { $C.Amber } else { $C.Text })
        $nm.Margin = New-Object Windows.Forms.Padding(4, 3, 12, 0)
        $who.Controls.AddRange(@($av, $nm))
    }

    $keep = @()
    $ctls = @($strip, $pic, $t, $sub, $chips, $who)
    $slotX = $W - 176 - 132
    if ($d.Max -gt 0) {
        $free = [math]::Max(0, $d.Max - $d.Humans)
        $slots = New-Text "$($d.Humans)/$($d.Max)" $F.Slots $C.Text
        $slots.AutoSize = $false; $slots.TextAlign = 'MiddleCenter'
        $slots.Size = New-Object Drawing.Size(120, 46); $slots.Location = New-Object Drawing.Point($slotX, 10)
        $pips = New-Object Windows.Forms.PictureBox
        $pips.Size = New-Object Drawing.Size(120, 12); $pips.Location = New-Object Drawing.Point($slotX, 60)
        $pips.BackColor = $bg; $pips.Image = Get-SlotPips $d.Humans $d.Max $C.Green $bg
        $freeText = switch ($free) { 0 { (L "Lleno") } 1 { (L "Queda 1") } default { ((L "Quedan {0}") -f $free) } }
        $slotsSub = New-Text (Get-UiText $freeText) $F.SlotsSub $(if ($free) { $C.Green } else { $C.Orange })
        $slotsSub.AutoSize = $false; $slotsSub.TextAlign = 'MiddleCenter'
        $slotsSub.Size = New-Object Drawing.Size(120, 20); $slotsSub.Location = New-Object Drawing.Point($slotX, 78)
        $ctls += @($slots, $pips, $slotsSub)
    }
    if ($null -ne $d.Ping) {
        $ping = New-Text "$($d.Ping) ms" $F.Ping (Get-PingColor $d.Ping)
        $ping.AutoSize = $false; $ping.TextAlign = 'MiddleRight'
        $ping.Size = New-Object Drawing.Size(160, 26); $ping.Location = New-Object Drawing.Point(($W - 176), 8)
        $ctls += $ping
    }
    if ($d.Here) {
        $hereLbl = New-Text (Get-UiText (L "Estás acá")) $F.Btn $C.Green
        $hereLbl.AutoSize = $false; $hereLbl.TextAlign = 'MiddleCenter'
        $hereLbl.Size = New-Object Drawing.Size(160, 34); $hereLbl.Location = New-Object Drawing.Point(($W - 176), 44)
        $ctls += $hereLbl
    } elseif ($d.Link) {
        $join = New-FlatButton (Get-UiText (L "Unirme")) $C.Accent $C.AccentHi 160 34
        $join.Location = New-Object Drawing.Point(($W - 176), 44); $join.Tag = $d.Link
        $join.add_Click({ Invoke-Join $this.Tag })
        $ctls += $join; $keep += $join
    }
    $card.Controls.AddRange([Windows.Forms.Control[]]$ctls)
    $faces = @($d.Members | ForEach-Object { if ($script:avatars[$_.Sid]) { $script:avatars[$_.Sid] } else { New-AvatarImage $_.Name } })
    Convert-CardToImage $card $keep {
        param($g, $w, $h)
        # Marco de 2 px alrededor de toda la tarjeta
        $pen = New-Object Drawing.Pen($edge, 2)
        $g.SmoothingMode = 'None'
        $g.DrawRectangle($pen, 1, 1, ($w - 2), ($h - 2))
        $g.SmoothingMode = 'AntiAlias'
        # Caras del grupo sobre la imagen, abajo a la izquierda (con borde del color del marco)
        $sz = 30; $fx = 12; $fy = $h - $sz - 10
        foreach ($img in ($faces | Select-Object -First 5)) {
            $g.FillRectangle((New-Object Drawing.SolidBrush($edge)), ($fx - 2), ($fy - 2), ($sz + 4), ($sz + 4))
            $g.DrawImage($img, $fx, $fy, $sz, $sz)
            $fx += $sz + 6
        }
    }
    return $card
}

function Show-Where {
    $data = Get-WhereData
    $show = $data -and ($data.Locs.Count -gt 0 -or $data.Count -gt 1)
    # Servers a consultar (si cambiaron, ya mismo; después cada 15 s)
    $addrs = if ($show) { @($data.Locs | Where-Object { $_.Server } | ForEach-Object { $_.Server }) } else { @() }
    $addrKey = $addrs -join ','
    if ($addrKey -ne $script:whereAddrs) { $script:whereAddrs = $addrKey; if ($addrs.Count) { Request-WhereInfo } }
    if ($addrs.Count) { if (-not $whereTimer.Enabled) { $whereTimer.Start() } } else { $whereTimer.Stop() }

    $cards = if ($show) { @($data.Locs | ForEach-Object { Get-WhereCardData $_ }) } else { @() }
    $key = if ($show) {
        "$(Get-CardWidth)|" + (($cards | ForEach-Object {
                    "$($_.Title)~$($_.Sub)~$($_.Map)~$($_.Humans)/$($_.Max)~$($_.Ping)~$($_.Link)~$($_.Here)~" +
                    (($_.Chips | ForEach-Object { $_[0] }) -join '+') + '~' + (($_.Members | ForEach-Object { "$($_.Name):$($_.Leader):$([bool]$script:avatars[$_.Sid])" }) -join '+')
                }) -join '||') + '|' + ($data.Others -join ';')
    } else { '' }
    if ($key -eq $script:whereKey) { return }
    $script:whereKey = $key

    Invoke-Frozen {
        $old = @($wherePanel.Controls); $wherePanel.Controls.Clear(); foreach ($ctl in $old) { $ctl.Dispose() }
        if (-not $show) { $wherePanel.Visible = $false; return }
        $y = 8
        $cap = New-Text (Get-UiText (L "Dónde está tu grupo")) $F.Btn $C.Amber
        $cap.Location = New-Object Drawing.Point(16, $y); $wherePanel.Controls.Add($cap)
        $y += 26
        foreach ($d in $cards) {
            $cardCtl = New-WhereCard $d
            $cardCtl.Location = New-Object Drawing.Point(16, $y)
            $wherePanel.Controls.Add($cardCtl)
            $y += $cardCtl.Height + 8
        }
        if ($data.Others.Count) {
            $o = New-Text ($data.Others -join '    ·    ') $F.Small $C.Dim
            $o.Location = New-Object Drawing.Point(18, $y); $wherePanel.Controls.Add($o)
            $y += 22
        }
        $wherePanel.Height = $y + 6
        $line = New-Object Windows.Forms.Panel
        $line.BackColor = RGB 74 58 36; $line.Height = 2; $line.Dock = 'Bottom'
        $wherePanel.Controls.Add($line)
        $wherePanel.Visible = $true
    }
}

# Mapa, nombre y jugadores de los servers donde está el grupo (consulta directa, sin Steam ni internet extra)
function Request-WhereInfo {
    $addrs = @($script:whereAddrs -split ',' | Where-Object { $_ })
    if (-not $addrs.Count -or $script:busy['whereinfo']) { return }
    Start-Async 'whereinfo' {
        param($finder, $addrs)
        $src = [IO.File]::ReadAllText($finder)
        $a = $src.IndexOf('# >>> BUSQUEDA'); $b = $src.IndexOf('# <<< BUSQUEDA')
        . ([scriptblock]::Create($src.Substring($a, $b - $a)))
        Invoke-InfoScan $addrs 40 1500
    } @((Join-Path $here 'finder.ps1'), [string[]]$addrs) {
        param($res, $err)
        foreach ($i in @($res)) { if ($i -and $i.Addr) { $script:whereInfo[[string]$i.Addr] = $i } }
        Update-Where
        # Respaldo: con datos nuevos del server, revisar si hay que esperar lugar o reintentar
        Invoke-FollowCheck
    }
}


# ---------------- seguir ----------------
# Se revisa con cada aviso del vigía. Un destino nuevo se confirma a los 2 s con un único temporizador.
$confirmTimer = New-Object Windows.Forms.Timer
$confirmTimer.Interval = 2100
$confirmTimer.add_Tick({ $this.Stop(); Invoke-FollowCheck })
$script:connectTo = ''; $script:connectAt = [datetime]::MinValue; $script:waitingSlot = $false
$script:lobbyJoinTo = ''; $script:lobbyJoinAt = [datetime]::MinValue   # última sala a la que te mandé
$script:slotLobby = ''      # esperando lugar en una partida a la que se entra por su sala (oficiales)
$script:directLobby = ''    # sala del líder al mandarte directo al server por lugar libre (plan B si falla)
$script:directFailed = @{}  # server -> $true si ya falló entrar directo por lugar libre (se usa la sala)
$script:joinTries = @{}     # server -> reintentos tras quedar afuera (tope, para no entrar en un bucle)
# ¿La última orden "connect" a este server no funcionó? (pasaron 10 s y Steam no dice que estés ahí).
# Antes eran 25 s: con el server lleno, tu amigo quedaba afuera todo ese rato sin que nadie lo vigilara.
# Si en realidad estabas cargando, no pasa nada: antes de reintentar se busca tu nombre en el server.
function Test-ConnectFailed([string]$server, [string]$myServer) {
    if ($myServer -eq $server -or $script:connectTo -ne $server) { return $false }
    return ((Get-Date) - $script:connectAt).TotalSeconds -ge 10
}
# ¿Te mandé a la sala del líder y no entraste? (8 s después no estás ni en la sala ni en su server).
# Pasa cuando la partida se llena justo mientras entrás: el juego dice "lleno" y la sala sigue sin vos.
function Test-LobbyJoinFailed([string]$bServer, [string]$bLobby, [string]$myServer, [string]$myLobby) {
    if (-not $bServer -or -not $bLobby -or $script:lobbyJoinTo -ne $bLobby) { return $false }
    if ($myLobby -eq $bLobby -or $myServer -eq $bServer) { return $false }
    return ((Get-Date) - $script:lobbyJoinAt).TotalSeconds -ge 8
}

# --- esperar lugar en el server del líder ---
# Un hilo chico (C#, un solo socket) le pregunta al server cada 1 s cuánta gente tiene (A2S_INFO, un paquete
# de ~25 bytes) y avisa a la ventana en cuanto hay un lugar. Solo existe mientras estás esperando: al entrar,
# si el líder se mueve, si pausás o cerrás la app, se apaga. Sin consultas a internet ni tareas pesadas.
if (-not ('L4dSlotWatch' -as [type])) {
    Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @"
using System;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using System.Windows.Forms;
public class L4dSlotWatch {
    volatile bool stop;
    public string Addr;
    static readonly byte[] Req = Build(null);
    static byte[] Build(byte[] challenge) {
        var q = new System.Collections.Generic.List<byte>(new byte[] { 255, 255, 255, 255, 0x54 });
        q.AddRange(Encoding.ASCII.GetBytes("Source Engine Query")); q.Add(0);
        if (challenge != null) q.AddRange(challenge);
        return q.ToArray();
    }
    // onFree(jugadores, máximo) se llama una vez, en el hilo de la ventana, al ver un lugar libre.
    // onSeen(jugadores, máximo, bots) se llama cada vez que cambia la cuenta (para el registro), y con
    // (-1, -1, -1) si el server deja de contestar 3 s seguidos. Los oficiales bloquean más de un minuto al que
    // pregunta más de ~1,5 veces por segundo (medido: cada 0,3 y 0,5 s se bloquea; cada 0,7 y 1 s, no):
    // por eso se pregunta cada 1 s y, si no contesta, cada 3 s hasta que vuelva.
    public static L4dSlotWatch Start(string addr, int intervalMs, Control ui, Action<int, int> onFree, Action<int, int, int> onSeen) {
        var w = new L4dSlotWatch(); w.Addr = addr;
        var t = new Thread(() => w.Loop(addr, intervalMs, ui, onFree, onSeen));
        t.IsBackground = true; t.Priority = ThreadPriority.BelowNormal; t.Start();
        return w;
    }
    void Loop(string addr, int intervalMs, Control ui, Action<int, int> onFree, Action<int, int, int> onSeen) {
        int lastP = -1, lastM = -1, lastB = -1;
        var lastReply = DateTime.UtcNow; bool silent = false;
        int c = addr.LastIndexOf(':');
        var ep = new IPEndPoint(IPAddress.Parse(addr.Substring(0, c)), int.Parse(addr.Substring(c + 1)));
        using (var udp = new UdpClient(0)) {
            udp.Client.ReceiveTimeout = 800;
            try { udp.Client.IOControl(-1744830452, new byte[] { 0, 0, 0, 0 }, null); } catch { }
            while (!stop) {
                var started = DateTime.UtcNow;
                try {
                    udp.Send(Req, Req.Length, ep);
                    var from = new IPEndPoint(IPAddress.Any, 0);
                    byte[] d = udp.Receive(ref from);
                    if (d.Length >= 9 && d[4] == 0x41) {   // el server pide el desafío: se repite con él
                        var r2 = Build(new byte[] { d[5], d[6], d[7], d[8] });
                        udp.Send(r2, r2.Length, ep);
                        d = udp.Receive(ref from);
                    }
                    if (d.Length > 6 && d[4] == 0x49) {
                        lastReply = DateTime.UtcNow;
                        if (silent) { silent = false; lastP = -1; }   // volvió a contestar: anotar la cuenta de nuevo
                        int p = 6;
                        for (int s = 0; s < 4; s++) { while (p < d.Length && d[p] != 0) p++; p++; }   // nombre, mapa, carpeta, juego
                        p += 2;   // appid
                        if (p + 1 < d.Length) {
                            int players = d[p], max = d[p + 1];
                            int bots = p + 2 < d.Length ? d[p + 2] : -1;
                            if ((players != lastP || max != lastM || bots != lastB) && onSeen != null && !stop) {
                                lastP = players; lastM = max; lastB = bots;
                                try { if (!ui.IsDisposed) ui.BeginInvoke(onSeen, players, max, bots); } catch { }
                            }
                            if (max > 0 && players < max && !stop) {
                                stop = true;
                                try { if (!ui.IsDisposed) ui.BeginInvoke(onFree, players, max); } catch { }
                                return;
                            }
                        }
                    }
                } catch { }
                if (!silent && (DateTime.UtcNow - lastReply).TotalSeconds >= 3 && !stop) {
                    silent = true;
                    try { if (!ui.IsDisposed && onSeen != null) ui.BeginInvoke(onSeen, -1, -1, -1); } catch { }
                }
                int left = (silent ? 3000 : intervalMs) - (int)(DateTime.UtcNow - started).TotalMilliseconds;
                if (left > 0 && !stop) Thread.Sleep(left);
            }
        }
    }
    public void Stop() { stop = true; }
}
"@
}
$script:slotWatch = $null; $script:slotTarget = ''; $script:slotSince = [datetime]::MinValue
function Sync-SlotWatch {
    $want = if ($script:waitingSlot) { $script:slotTarget } else { '' }
    if ($script:slotWatch -and $script:slotWatch.Addr -eq $want) { return }
    if ($script:slotWatch) { $script:slotWatch.Stop(); $script:slotWatch = $null; Write-AppLog 'Dejo de esperar lugar.' }
    if (-not $want) { return }
    $script:slotSince = Get-Date
    Write-AppLog "No entraste a $want (lleno). Lo miro cada 1 s y te meto apenas se libere un lugar."
    try {
        $script:slotWatch = [L4dSlotWatch]::Start($want, 1000, $form,
            [Action[int, int]] { param($pl, $mx) Invoke-SlotFree $pl $mx },
            [Action[int, int, int]] { param($pl, $mx, $bt) if ($pl -lt 0) { Write-AppLog "Server que espero: no contesta (¿me bloqueó?). Pruebo cada 3 s." } else { Write-AppLog "Server que espero: $pl/$mx (bots: $bt)" } })
    }
    catch { Write-AppLog "No pude vigilar el server: $($_.Exception.Message)" }
}
# Se liberó un lugar: conectar ya, sin la confirmación de 2 s (acá cada segundo cuenta)
# $via = '' si lo vio la vigilancia del server; si no, quién avisó (p. ej. la consola del líder)
function Invoke-SlotFree([int]$players, [int]$max, [string]$via = '') {
    $addr = if ($script:slotWatch) { $script:slotWatch.Addr } else { '' }
    if ($script:slotWatch) { try { $script:slotWatch.Stop() } catch {} }
    $script:slotWatch = $null
    $b = if ($script:steamNow) { @($script:steamNow.friends | Where-Object { [string]$_.id -eq $script:groupLeader }) | Select-Object -First 1 }
    if (-not $addr -or -not (Test-Following) -or -not $b -or [string]$b.server -ne $addr -or [string]$script:steamNow.me.server -eq $addr) {
        Write-AppLog "Lugar libre en $addr, pero ya no hace falta (te moviste, pausaste o el líder cambió)."
        Invoke-FollowCheck; return
    }
    $seen = if ($via) { $via } else { "$players/$max" }
    Write-AppLog ("Lugar libre en {0} ({1}) tras {2:N0} s esperando: entro ya." -f $addr, $seen, ((Get-Date) - $script:slotSince).TotalSeconds)
    $script:waitingSlot = $false; $script:pendingAction = ''; $confirmTimer.Stop()
    $script:joinedServer = $addr
    $script:joinTries[$addr] = 1 + [int]$script:joinTries[$addr]
    # Directo al server: es lo más rápido (por la sala tardaba ~2 s más y a veces no entraba). Solo si ya
    # falló directo en este server (algunos no aceptan conexiones directas), se entra por la sala del líder.
    if ($script:slotLobby -and $script:directFailed[$addr]) {
        $url = "steam://joinlobby/550/$($script:slotLobby)/$($script:groupLeader)"
    } else {
        $url = "steam://connect/$addr"
        $script:lobbyJoinTo = ''   # que no cuente como "no entraste a la sala" la sala de antes
    }
    $script:directLobby = $script:slotLobby
    $script:slotLobby = ''
    # Sin mirar antes la lista de jugadores (tardaba hasta 1,5 s): Steam ya dijo que no estás ahí, y cada
    # décima cuenta porque otro puede ocupar el lugar. Se trae el juego adelante: estás esperando para entrar.
    $script:slotOrderAt = Get-Date; $script:slotOrderAddr = $addr
    Invoke-FollowCommand $url -Bring
    $status.Text = ((L "Se liberó un lugar en el server de {0}: entrando...") -f $(Get-FriendName $script:groupLeader))
}
$script:slotOrderAt = [datetime]::MinValue; $script:slotOrderAddr = ''

# --- consola del juego: saber al instante que alguien se fue del server del líder ---
# El server tarda hasta ~25 s en decir que hay un lugar libre (sigue contando al que se fue), pero el lugar
# ya está libre: el juego del líder muestra "Player X left the game" en el momento. Para leerlo, el juego
# tiene que guardar su consola en un archivo (left4dead2\console.log). En L4D2 eso solo se puede con la
# opción de lanzamiento -condebug (con_logfile está bloqueado: "Unknown command"). Steam la guarda en
# userdata\<cuenta>\config\localconfig.vdf, que lee al abrir y reescribe al cerrar: para agregarla hay que
# cerrar Steam, editar y volver a abrirlo. Lo hace la app con un clic (menú de la rueda), si el jugador acepta.
$script:conLogPath = ''; $script:conLogPos = -1L
try { $gp = if ($env:L4D2_GAME_DIR) { $env:L4D2_GAME_DIR } else { Find-L4D2Path }; if ($gp) { $script:conLogPath = Join-Path $gp 'left4dead2\console.log' } } catch {}
function Get-LocalConfigPath {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam -or -not $script:me) { return $null }
    $acc = [int64]$script:me - 76561197960265728
    $p = Join-Path $steam "userdata\$acc\config\localconfig.vdf"
    if (Test-Path $p) { return $p } else { return $null }
}
# Agrega o saca -condebug de las opciones de lanzamiento de L4D2 (app 550) en el texto de localconfig.vdf.
# Recorre las llaves para encontrar UserLocalConfigStore > Software > Valve > Steam > apps > 550 (el archivo
# tiene otros "550" en otras secciones). Respeta las demás opciones. Devuelve Found/Changed/On/Text.
function Edit-LaunchOptions([string]$text, [bool]$on) {
    $want = @('userlocalconfigstore', 'software', 'valve', 'steam', 'apps', '550')
    $stack = New-Object Collections.Generic.List[string]
    $key = $null; $lo = $null; $appClose = $null; $appsClose = $null
    foreach ($m in [regex]::Matches($text, '"((?:[^"\\]|\\.)*)"|\{|\}')) {
        if ($m.Value -eq '{') { $stack.Add($(if ($null -ne $key) { $key.ToLower() } else { '' })); $key = $null; continue }
        if ($m.Value -eq '}') {
            $path = ($stack -join '/')
            if ($path -eq ($want -join '/') -and -not $appClose) { $appClose = $m }
            if ($path -eq ($want[0..4] -join '/') -and -not $appsClose) { $appsClose = $m }
            if ($stack.Count) { $stack.RemoveAt($stack.Count - 1) }
            $key = $null; continue
        }
        if ($null -eq $key) { $key = $m.Groups[1].Value; continue }
        if ($key -ieq 'LaunchOptions' -and ($stack -join '/') -eq ($want -join '/')) { $lo = $m.Groups[1] }
        $key = $null
    }
    $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $rx = '(^|\s)-condebug(?=\s|$)'
    if ($lo) {
        $has = $lo.Value -match $rx
        if ($has -eq $on) { return @{ Found = $true; Changed = $false; On = $on; Text = $text } }
        $v = if ($on) { ($lo.Value.Trim() + ' -condebug').Trim() } else { (($lo.Value -replace $rx, '$1') -replace '\s{2,}', ' ').Trim() }
        return @{ Found = $true; Changed = $true; On = $on; Text = $text.Substring(0, $lo.Index) + $v + $text.Substring($lo.Index + $lo.Length) }
    }
    if (-not $on) { return @{ Found = [bool]($appClose -or $appsClose); Changed = $false; On = $false; Text = $text } }
    $close = if ($appClose) { $appClose } else { $appsClose }
    if (-not $close) { return @{ Found = $false; Changed = $false; On = $false; Text = $text } }
    $ls = $text.LastIndexOf("`n", [Math]::Max($close.Index - 1, 0)) + 1
    $ind = $text.Substring($ls, $close.Index - $ls)
    $add = if ($appClose) { "$ind`t`"LaunchOptions`"`t`t`"-condebug`"$nl" }
    else { "$ind`t`"550`"$nl$ind`t{$nl$ind`t`t`"LaunchOptions`"`t`t`"-condebug`"$nl$ind`t}$nl" }
    return @{ Found = $true; Changed = $true; On = $true; Text = $text.Substring(0, $ls) + $add + $text.Substring($ls) }
}
function Test-CondebugOn {
    $p = Get-LocalConfigPath
    if (-not $p) { return $false }
    try { $r = Edit-LaunchOptions ([IO.File]::ReadAllText($p)) $true; return ($r.Found -and -not $r.Changed) } catch { return $false }
}
$script:condebugOn = $false
# Cierra Steam, cambia la opción y lo vuelve a abrir (en segundo plano: tarda unos segundos)
function Set-Condebug([bool]$on) {
    $cfg = Get-LocalConfigPath
    $exe = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamExe
    if (-not $cfg -or -not $exe) { $status.Text = (L "No encontré la configuración de Steam en esta PC."); return }
    Write-AppLog "Aviso al instante: $(if ($on) { 'activando' } else { 'desactivando' }) -condebug (reinicio Steam)."
    $status.Text = (L "Reiniciando Steam para cambiar la opción del juego...")
    Start-Async 'condebug' {
        param($exe, $cfg, $on, $fn)
        . ([scriptblock]::Create("function Edit-LaunchOptions { $fn }"))
        $was = [bool](Get-Process steam -ErrorAction SilentlyContinue)
        if ($was) {
            Start-Process $exe -ArgumentList '-shutdown'
            $end = (Get-Date).AddSeconds(60)
            while ((Get-Process steam -ErrorAction SilentlyContinue) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 500 }
            if (Get-Process steam -ErrorAction SilentlyContinue) { return @{ Ok = $false; Err = 'Steam no se cerró' } }
            Start-Sleep -Seconds 2   # que termine de escribir sus archivos
        }
        try {
            $r = Edit-LaunchOptions ([IO.File]::ReadAllText($cfg)) $on
            if ($r.Changed) {
                if (-not (Test-Path "$cfg.q4d-copia")) { Copy-Item $cfg "$cfg.q4d-copia" }   # copia, por las dudas
                [IO.File]::WriteAllText($cfg, $r.Text, (New-Object Text.UTF8Encoding $false))
            }
            $res = @{ Ok = [bool]$r.Found; Changed = $r.Changed; Err = $(if (-not $r.Found) { 'no encontré la sección de L4D2' } else { '' }) }
        } catch { $res = @{ Ok = $false; Err = $_.Exception.Message } }
        if ($was) { Start-Process $exe }
        return $res
    } @($exe, $cfg, $on, ${function:Edit-LaunchOptions}.ToString()) {
        param($res, $err)
        $r = Get-First $res
        if ($err -or -not $r -or -not $r.Ok) {
            $why = if ($err) { $err } elseif ($r) { $r.Err } else { '?' }
            Write-AppLog "Aviso al instante: no pude cambiar -condebug: $why"
            $status.Text = (L "No pude cambiar la opción del juego. Probá de nuevo con Steam abierto y el juego cerrado.")
            return
        }
        $script:condebugOn = Test-CondebugOn
        Write-AppLog "Aviso al instante: -condebug $(if ($script:condebugOn) { 'activado' } else { 'desactivado' }) (cambió: $($r.Changed))."
        $status.Text = if ($script:condebugOn) { (L "Listo: desde la próxima vez que abras el juego, tu grupo se entera al instante cuando se libera un lugar.") } else { (L "Listo: saqué la opción del juego.") }
    }
}
function Show-CondebugSetup {
    if (Get-Process left4dead2 -ErrorAction SilentlyContinue) { $status.Text = (L "Cerrá el juego y tocá esto de nuevo: para cambiar la opción hay que reiniciar Steam."); return }
    $on = -not $script:condebugOn
    $d = New-CondebugDialog $on
    try { if ($d.ShowDialog($form) -eq 'OK') { Set-Condebug $on } } finally { $d.Dispose() }
}
function New-CondebugDialog([bool]$on) {
    $d = New-Object Windows.Forms.Form
    $d.Text = (L "Aviso al instante de lugar libre"); $d.FormBorderStyle = 'FixedDialog'; $d.MaximizeBox = $false; $d.MinimizeBox = $false
    $d.StartPosition = 'CenterParent'; $d.ShowInTaskbar = $false; $d.BackColor = $C.Panel; $d.ForeColor = $C.Text
    $d.ClientSize = New-Object Drawing.Size(480, 250)
    if ($form.Icon) { $d.Icon = $form.Icon }
    $title = New-Text (Get-UiText (L "Aviso al instante de lugar libre")) $F.H $C.Text
    $title.Location = New-Object Drawing.Point(20, 16)
    $msg = if ($on) { (L "Cuando alguien se va del server, el server tarda hasta 25 s en mostrar el lugar libre. Con esto, tu juego lo ve en el momento y la app le avisa a tu grupo para que entre ya. Alcanza con que lo active el líder.") + "`r`n`r`n" + (L "Para activarlo, la app cierra Steam, agrega la opción -condebug al juego (tus otras opciones quedan igual) y lo vuelve a abrir.") }
    else { (L "La app cierra Steam, saca la opción -condebug del juego y lo vuelve a abrir.") }
    $info = New-Text $msg $F.Body $C.Dim
    $info.AutoSize = $false; $info.Size = New-Object Drawing.Size(440, 130); $info.Location = New-Object Drawing.Point(20, 54)
    $ok = New-FlatButton $(if ($on) { (L "Activar") } else { (L "Desactivar") }) $C.Accent $C.AccentHi 120 34
    $ok.Location = New-Object Drawing.Point(340, 200); $ok.DialogResult = 'OK'
    $cancel = New-FlatButton (L "Cancelar") $C.Card $C.CardHi 110 34
    $cancel.Location = New-Object Drawing.Point(220, 200); $cancel.DialogResult = 'Cancel'; $d.CancelButton = $cancel
    $d.Controls.AddRange(@($title, $info, $cancel, $ok))
    return $d
}
# Que el archivo no crezca para siempre: si el juego está cerrado y pasa de 5 MB, se borra (lo vuelve a crear).
function Reset-GameConsoleLog {
    if (-not $script:conLogPath -or -not (Test-Path $script:conLogPath)) { return }
    if (Get-Process left4dead2 -ErrorAction SilentlyContinue) { return }
    if ((Get-Item $script:conLogPath).Length -gt 5MB) { try { Remove-Item $script:conLogPath -Force } catch {} }
}
# Líneas de la consola que dicen que alguien se fue (el mismo texto que aparece en pantalla)
$script:conLeftRx = @('Player (.+?) left the game', '^Dropped (.+?) from server')
function Read-GameConsole {
    if (-not $script:conLogPath) { return }
    $fi = New-Object IO.FileInfo $script:conLogPath
    if (-not $fi.Exists) { $script:conLogPos = 0L; return }
    if ($script:conLogPos -lt 0) { $script:conLogPos = $fi.Length; return }   # al abrir la app: solo lo nuevo
    if ($fi.Length -lt $script:conLogPos) { $script:conLogPos = 0L }          # el archivo se borró y empezó de nuevo
    if ($fi.Length -eq $script:conLogPos) { return }
    $text = ''
    try {
        $fs = New-Object IO.FileStream($script:conLogPath, 'Open', 'Read', ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        try {
            [void]$fs.Seek($script:conLogPos, 'Begin')
            $buf = New-Object byte[] ([Math]::Min($fi.Length - $script:conLogPos, 1MB))
            $n = $fs.Read($buf, 0, $buf.Length)
            $end = [Array]::LastIndexOf($buf, [byte]10, [Math]::Max($n - 1, 0))   # solo líneas completas
            if ($end -lt 0) { return }
            $text = [Text.Encoding]::UTF8.GetString($buf, 0, $end + 1)
            $script:conLogPos += $end + 1
        } finally { $fs.Dispose() }
    } catch { return }
    $left = @(foreach ($line in $text -split "`r?`n") {
            foreach ($rx in $script:conLeftRx) { if ($line -match $rx) { $line.Trim(); break } }
        })
    # Al salir vos del server, el juego escribe "left the game" de todos los demás de golpe: no es un lugar libre
    if ($left.Count -ge 3) { Write-AppLog "Consola: $($left.Count) salidas juntas (saliste vos del server): no aviso."; return }
    foreach ($l in $left) { Send-SlotFreeSignal '' $l }
}
# Sos el líder y alguien se fue de tu server: avisarle al grupo por su canal de ntfy (el que espera lugar
# entra ya, sin esperar a que el server lo cuente). Si nadie espera, las apps del grupo lo ignoran.
$script:freeSentAt = [datetime]::MinValue
function Send-SlotFreeSignal([string]$who, [string]$line) {
    $server = if ($script:steamNow) { [string]$script:steamNow.me.server } else { '' }
    if ($script:groupLeader -or $script:groupCount -lt 2 -or $server -notmatch '^\d{1,3}(\.\d{1,3}){3}:\d+$') { return }
    Write-AppLog "Consola: se fue alguien de $server ($line): aviso al grupo."
    if (-not $script:me -or $Screenshot -or $env:L4D2_TEST_NOGROUP -or (Test-NtfyPaused)) { return }
    if (((Get-Date) - $script:freeSentAt).TotalSeconds -lt 2) { return }
    $script:freeSentAt = Get-Date
    $body = @{ h = (Get-SidHash $script:me); free = $server; t = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() } | ConvertTo-Json -Compress
    Start-Async 'free' {
        param($ch, $body)
        [void](Invoke-RestMethod -Method Post -Uri "https://ntfy.sh/$ch" -TimeoutSec 5 -Body ([Text.Encoding]::UTF8.GetBytes($body)) -ContentType 'text/plain; charset=utf-8')
    } @($script:myChannel, $body) {
        param($res, $err)
        if ($err) { Write-AppLog "No pude avisar el lugar libre por ntfy: $err"; Set-NtfyError $err }
    }
}
# Llegó el aviso del líder: si estás esperando lugar justo en ese server, entrar ya
function Receive-SlotFreeSignal([string]$h, [string]$free, [long]$sent) {
    if (-not $script:groupLeader -or $free -notmatch '^\d{1,3}(\.\d{1,3}){3}:\d+$') { return }
    $lh = Get-SidHash $script:groupLeader
    $root = try { Get-PartyRoot $lh $script:partyMap } catch { '' }
    if ($h -ne $lh -and $h -ne $root) { return }
    $ms = if ($sent) { [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() - $sent } else { 0 }
    if (-not (Test-Following) -or -not $script:waitingSlot -or $script:slotTarget -ne $free) {
        Write-AppLog "Aviso del líder: se liberó un lugar en $free ($ms ms), pero no estoy esperando lugar ahí."
        return
    }
    Invoke-SlotFree 0 0 "aviso de la consola del líder, $ms ms"
}
$conTimer = New-Object Windows.Forms.Timer
$conTimer.Interval = 300
$conTimer.add_Tick({ try { Read-GameConsole } catch {} })
if (-not $Screenshot) {
    try { Reset-GameConsoleLog } catch {}
    $script:condebugOn = Test-CondebugOn
    Write-AppLog "Aviso al instante de lugar libre (-condebug): $(if ($script:condebugOn) { 'activado' } else { 'desactivado' })."
    $conTimer.Start()
}

# Manda la orden de entrar, salvo que ya estés en ese server (tu nombre en su lista de jugadores):
# repetir la orden mientras cargás te puede sacar de la partida.
function Invoke-JoinUnlessThere([string]$server, [string]$url, [string]$msg) {
    $script:checkJoin = @{ Server = $server; Url = $url; Msg = $msg }
    Start-Async 'joincheck' {
        param($finder, $addr)
        $src = [IO.File]::ReadAllText($finder)
        $a = $src.IndexOf('# >>> BUSQUEDA'); $b = $src.IndexOf('# <<< BUSQUEDA')
        . ([scriptblock]::Create($src.Substring($a, $b - $a)))
        $pl = Invoke-PlayerScan @($addr) 1500
        $list = if ($pl.ContainsKey($addr)) { @($pl[$addr]) } else { @() }
        [pscustomobject]@{ Names = @($list | ForEach-Object { [string]$_.Name }) }
    } @((Join-Path $here 'finder.ps1'), $server) {
        param($res2, $err2)
        $j = $script:checkJoin
        if (-not $j -or -not (Test-Following)) { return }
        $chk = Get-First $res2
        if ($chk -and $script:myName -and @($chk.Names) -contains $script:myName) {
            Write-AppLog "Ya estás en $($j.Server) (te vi en la lista de jugadores): no mando nada."
            $script:connectTo = ''; $script:lobbyJoinTo = ''
            $status.Text = ((L "Ya estás en el server de {0}.") -f $(Get-FriendName $script:groupLeader))
            return
        }
        Invoke-FollowCommand $j.Url
        $status.Text = $j.Msg
    }
}
# Después de cada orden (connect: 10 s; sala: 8 s): si no entraste, pasar a esperar lugar sin depender de otro aviso
$failCheck = New-Object Windows.Forms.Timer
$failCheck.Interval = 10500
$failCheck.add_Tick({ $this.Stop(); Invoke-FollowCheck })

function Invoke-FollowCheck {
    Invoke-FollowCheckCore
    Sync-SlotWatch
}
function Invoke-FollowCheckCore {
    $wasWaiting = $script:waitingSlot; $waitAddr = $script:slotTarget
    $script:waitingSlot = $false
    if (-not (Test-Following)) { return }
    $fid = $script:groupLeader
    $name = Get-FriendName $fid
    if (-not $script:steamNow) { $status.Text = ((L "Para seguir a {0}, abrí L4D2: la app mira en tu Steam dónde está mientras jugás.") -f $name); return }
    $b = @($script:steamNow.friends | Where-Object { [string]$_.id -eq $fid })
    if (-not $b.Count) { $status.Text = ((L "{0} no está jugando L4D2 ahora.") -f $name); return }
    $b = $b[0]; $mine = $script:steamNow.me
    $bServer = [string]$b.server; $bLobby = [string]$b.lobby; $myServer = [string]$mine.server; $myLobby = [string]$mine.lobby

    # Para medir la espera de lugar: cuánto tardaste en entrar después de la orden, o si entraste a mano
    if ($script:slotOrderAddr) {
        $secs = ((Get-Date) - $script:slotOrderAt).TotalSeconds
        if ($myServer -eq $script:slotOrderAddr) {
            Write-AppLog ("Entraste a {0}: Steam te muestra ahí {1:N1} s después de la orden por lugar libre." -f $myServer, $secs)
            $script:slotOrderAddr = ''
        } elseif ($secs -gt 60) {
            Write-AppLog "A 60 s de la orden por lugar libre, Steam no te muestra en $($script:slotOrderAddr) (no entraste o se ocupó el lugar)."
            $script:slotOrderAddr = ''
        }
    } elseif ($wasWaiting -and $waitAddr -and $myServer -eq $waitAddr) {
        Write-AppLog ("Entraste a {0} por tu cuenta tras {1:N0} s esperando lugar: la app no vio el lugar libre antes." -f $myServer, ((Get-Date) - $script:slotSince).TotalSeconds)
    }

    $state = "$bServer|$bLobby"
    if ($state -ne $script:leaderState) { Write-AppLog "Líder ${name}: server='$bServer' lobby='$bLobby'   (yo: server='$myServer' lobby='$myLobby')" }
    $prevLobby = $script:leaderLobby   # lobby del lider antes del ultimo cambio
    if ($state -ne $script:leaderState) { $script:leaderLobby = $bLobby }
    $script:leaderState = $state

    # Recién te llevé por un aviso al instante del líder: Steam tarda 1-3 s en mostrar que se movió, y
    # mientras tanto dice que sigue donde estaba. Hasta que Steam lo muestre en el destino nuevo (o 10 s),
    # no hacer caso a lo viejo: si no, te mandaría de vuelta a la partida anterior.
    if ($script:goTarget) {
        if ($bLobby -eq $script:goTarget -or $bServer -eq $script:goTarget) { $script:goTarget = '' }
        elseif ((Get-Date) -lt $script:goUntil) { $script:pendingAction = ''; $confirmTimer.Stop(); return }
        else { Write-AppLog "Steam no mostró al líder en $($script:goTarget) a los 10 s: sigo lo que dice Steam."; $script:goTarget = '' }
    }

    # Reglas (cualquier orden de mas saca al juego de la partida en la que estás):
    # - Si ya estás en su mismo server o lobby, no se hace nada.
    # - Si entraste a su lobby, al arrancar la partida el juego te lleva con el lobby: no conectar a mano.
    # - Un destino nuevo se confirma si sigue igual 2 s (para no reaccionar a estados de paso).
    # - Antes de conectar a un server, si Steam no dice dónde estás, se mira tu nombre en su lista de jugadores.
    $action = ''
    # Entraste (a su sala o a su server): no hay nada que reintentar
    if (($myLobby -and $myLobby -eq $script:lobbyJoinTo) -or ($myServer -and $myServer -eq $bServer)) { $script:lobbyJoinTo = ''; $script:joinTries = @{}; $script:directLobby = '' }
    $tooMany = $bServer -and [int]$script:joinTries[$bServer] -ge 4
    if ($bServer) {
        if ($myServer -eq $bServer) {
            $script:joinedServer = $bServer; if ($bLobby) { $script:followLobby = $bLobby }
            $status.Text = ((L "Estás en el server de {0}. Si se cambia de server o arma otro lobby, te llevo.") -f $name)
        } elseif ($tooMany -and ((Test-LobbyJoinFailed $bServer $bLobby $myServer $myLobby) -or ($bServer -eq $script:joinedServer -and (Test-ConnectFailed $bServer $myServer)))) {
            $status.Text = ((L "No pude meterte en el server de {0} después de 4 intentos. Entrá a mano o esperá a que se mueva.") -f $name)
        } elseif (Test-LobbyJoinFailed $bServer $bLobby $myServer $myLobby) {
            # Te mandé a su sala y no entraste: la partida se llenó justo. Se vigila el server cada 1 s y,
            # apenas hay lugar (o si ya lo hay), se entra de nuevo por la sala.
            # (se compara con cómo estaba antes de este chequeo: waitingSlot se pone en $false al empezar cada uno)
            if (-not $wasWaiting -or $waitAddr -ne $bServer) { Write-AppLog "No entraste a la sala $bLobby de $name (partida llena?): espero lugar en $bServer." }
            $script:waitingSlot = $true; $script:slotTarget = $bServer; $script:slotLobby = $bLobby
            $script:joinedServer = $bServer
            $status.Text = ((L "La partida de {0} se llenó mientras entrabas: te meto apenas se libere un lugar.") -f $name)
        } elseif ($bServer -eq $script:joinedServer -and (Test-ConnectFailed $bServer $myServer)) {
            # Te mandé a su server pero no entraste (casi siempre: estaba lleno). Se mira el server cada 1 s
            # (L4dSlotWatch) y apenas se libera un lugar se conecta en el momento.
            # Siempre en vivo: si ya hay lugar, la vigilancia lo ve en la primera consulta y entra en el momento
            # (antes se usaba la lista de la última búsqueda, que puede tener minutos).
            # Si fue la entrada directa por lugar libre a una partida con sala, la próxima vez se entra por la sala.
            $lobbyNext = ''
            if ($script:directLobby -and $bLobby -eq $script:directLobby) {
                if (-not $script:directFailed[$bServer]) { Write-AppLog "No entraste directo a $bServer tras el lugar libre: la próxima vez entro por la sala $bLobby." }
                $script:directFailed[$bServer] = $true; $lobbyNext = $bLobby
            }
            $script:waitingSlot = $true; $script:slotTarget = $bServer; $script:slotLobby = $lobbyNext
            $status.Text = ((L "El server de {0} está lleno: te meto apenas se libere un lugar.") -f $name)
        } elseif ($bServer -eq $script:joinedServer) {
            $status.Text = ((L "Ya te llevé al server de {0} ({1}). Te llevo de nuevo cuando se mueva.") -f $name, $bServer)
        } elseif (($bLobby -and ($myLobby -eq $bLobby -or $script:followLobby -eq $bLobby)) -or (-not $bLobby -and $script:followLobby -and $prevLobby -eq $script:followLobby)) {
            $script:joinedServer = $bServer
            Write-AppLog "Su lobby arrancó en ${bServer}: entrás con el lobby, no mando nada."
            $status.Text = ((L "La partida del lobby de {0} arrancó: entrás con el lobby.") -f $name)
        } else { $action = "connect|$bServer" }
    } elseif ($bLobby) {
        if ($myLobby -eq $bLobby -or $script:followLobby -eq $bLobby) { $status.Text = ((L "Estás en el lobby de {0}.") -f $name) }
        else { $action = "lobby|$bLobby" }
    } else {
        $script:followLobby = ''   # volvió al menú sin lobby: lo próximo es nuevo
        $status.Text = ((L "{0} está en el menú del juego. Cuando entre a un server o arme un lobby, te llevo.") -f $name)
    }
    if (-not $action) { $script:pendingAction = ''; $confirmTimer.Stop(); return }
    if ($script:pendingAction -ne $action) {
        $script:pendingAction = $action; $script:pendingSince = Get-Date
        Write-AppLog "Nuevo destino: $action (lo confirmo en 2 s)"
        $confirmTimer.Stop(); $confirmTimer.Start()
        return
    }
    if (((Get-Date) - $script:pendingSince).TotalSeconds -lt 2) { if (-not $confirmTimer.Enabled) { $confirmTimer.Start() }; return }
    $script:pendingAction = ''
    $kind, $target = $action -split '\|', 2
    if ($kind -eq 'lobby') {
        $script:followLobby = $target; $script:joinedServer = ''
        Invoke-FollowCommand "steam://joinlobby/550/$target/$fid"
        $status.Text = ((L "{0} está en un lobby. Te llevo...") -f $name)
        return
    }
    $script:joinedServer = $target
    if ($bLobby) { $script:followLobby = $bLobby }   # entrar a su server te mete en su lobby
    if ($myServer) {
        # Steam dice que estás en otro server: ir directo
        Invoke-FollowCommand "steam://connect/$target"
        $status.Text = ((L "{0} está en otro server: te llevo.") -f $name)
        return
    }
    # Steam no dice dónde estás: mirar si ya estás en ese server (tu nombre en su lista de jugadores)
    $script:checkTarget = $target
    Start-Async 'followcheck' {
        param($finder, $addr)
        $src = [IO.File]::ReadAllText($finder)
        $a = $src.IndexOf('# >>> BUSQUEDA'); $b = $src.IndexOf('# <<< BUSQUEDA')
        . ([scriptblock]::Create($src.Substring($a, $b - $a)))
        $pl = Invoke-PlayerScan @($addr) 2000
        $list = if ($pl.ContainsKey($addr)) { @($pl[$addr]) } else { @() }
        [pscustomobject]@{ Names = @($list | ForEach-Object { [string]$_.Name }) }
    } @((Join-Path $here 'finder.ps1'), $target) {
        param($res2, $err2)
        if (-not (Test-Following)) { return }
        $target = $script:checkTarget
        $who = Get-FriendName $script:groupLeader
        $chk = Get-First $res2
        if ($chk -and $script:myName -and @($chk.Names) -contains $script:myName) {
            Write-AppLog "Ya estás en $target (te vi en la lista de jugadores): no reconecto."
            $script:connectTo = ''   # no hace falta reintentar
            $status.Text = ((L "Ya estás en el server de {0}.") -f $who)
            return
        }
        Invoke-FollowCommand "steam://connect/$target"
        $status.Text = ((L "{0} está en un server: te llevo.") -f $who)
    }
}


# --- volver a poner el juego adelante despues de mandarle una orden ---
# Abrir un link steam:// le saca el foco al juego (en pantalla completa se minimiza). Si el juego estaba
# adelante cuando la app mando la orden, durante 15 s se lo vuelve a traer cada vez que lo pierde.
if (-not ('GameFocus' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
public static class GameFocus {
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool attach);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    public static IntPtr Window() {
        foreach (var p in Process.GetProcessesByName("left4dead2")) { if (p.MainWindowHandle != IntPtr.Zero) return p.MainWindowHandle; }
        return IntPtr.Zero;
    }
    public static bool IsFront() { IntPtr h = Window(); return h != IntPtr.Zero && GetForegroundWindow() == h && !IsIconic(h); }
    public static bool Restore() {
        IntPtr h = Window();
        if (h == IntPtr.Zero) return false;
        if (GetForegroundWindow() == h && !IsIconic(h)) return true;
        if (IsIconic(h)) ShowWindow(h, 9);   // SW_RESTORE
        uint fg = GetWindowThreadProcessId(GetForegroundWindow(), IntPtr.Zero), me = GetCurrentThreadId();
        bool att = fg != 0 && fg != me && AttachThreadInput(me, fg, true);
        bool ok = SetForegroundWindow(h);
        BringWindowToTop(h);
        if (att) AttachThreadInput(me, fg, false);
        if (!ok) { keybd_event(0x12, 0, 0, UIntPtr.Zero); keybd_event(0x12, 0, 2, UIntPtr.Zero); ok = SetForegroundWindow(h); }   // Alt: Windows deja cambiar el foco
        return ok;
    }
}
"@
}
$script:refocusUntil = [datetime]::MinValue
$refocusTimer = New-Object Windows.Forms.Timer
$refocusTimer.Interval = 300
$refocusTimer.add_Tick({
        if ((Get-Date) -gt $script:refocusUntil) { $refocusTimer.Stop(); return }
        try { if (-not [GameFocus]::IsFront()) { $ok = [GameFocus]::Restore(); if (-not $script:refocusLogged) { Write-AppLog "El juego perdió el foco tras la orden: lo traigo de vuelta ($ok)"; $script:refocusLogged = $true } } } catch {}
    })

# Manda una orden steam:// al juego (seguir) y, si el juego estaba adelante, lo mantiene adelante
function Invoke-FollowCommand([string]$url, [switch]$Bring) {
    $front = $false
    try { $front = [GameFocus]::IsFront() } catch {}
    Write-AppLog "ORDEN: $url  (juego adelante: $front$(if ($Bring -and -not $front) { '; lo traigo adelante' }))"
    if ($Bring -and -not $front) { try { [void][GameFocus]::Restore() } catch {}; $front = $true }
    if (-not $front) { [System.Media.SystemSounds]::Asterisk.Play() }   # jugando no: ya se ve que el juego conecta
    if ($url -like 'steam://connect/*') { $script:connectTo = $url.Substring(16); $script:connectAt = Get-Date; $failCheck.Stop(); $failCheck.Start() }
    # Sala: anotar a cuál y cuándo, para darse cuenta si no entraste (sala o partida llena)
    if ($url -match '^steam://joinlobby/550/(\d+)') { $script:lobbyJoinTo = $Matches[1]; $script:lobbyJoinAt = Get-Date; $failCheck.Stop(); $failCheck.Start() }
    Start-Process $url
    if ($front) { $script:refocusUntil = (Get-Date).AddSeconds(15); $script:refocusLogged = $false; $refocusTimer.Start() }
}


# --- pruebas (oculto): Ctrl+Shift+P abre un menu para correr pruebas de Steam en una consola aparte ---
function Start-SteamTest([string]$mode) {
    try {
        $game = Find-L4D2Path
        if (-not $game) { $status.Text = (L "No encuentro Left 4 Dead 2 instalado."); return }
        $dll = Join-Path $game 'bin\steam_api.dll'
        $ps32 = Join-Path $env:WINDIR 'SysWOW64\WindowsPowerShell\v1.0\powershell.exe'
        if (-not (Test-Path $ps32)) { $ps32 = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe' }
        $log = Join-Path $here 'prueba-steam.log'
        $a = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Dll "{1}" -RpTest -RpMode {2} -RpLog "{3}"' -f (Join-Path $here 'lobbies.ps1'), $dll, $mode, $log
        Start-Process $ps32 -ArgumentList $a
        Write-AppLog "Prueba de Steam ($mode)"
        $status.Text = 'Prueba de Steam abierta en otra ventana.'
    } catch { $status.Text = ((L "No pude abrir la prueba: {0}") -f $($_.Exception.Message)) }
}
$menuTests = New-Object Windows.Forms.ContextMenuStrip
[void]$menuTests.Items.Add('Prueba de Steam: escribir (el que lidera)', $null, { Start-SteamTest 'write' })
[void]$menuTests.Items.Add('Prueba de Steam: leer (el amigo)', $null, { Start-SteamTest 'read' })
$form.KeyPreview = $true
$form.add_KeyDown({
        if ($_.Control -and $_.Shift -and $_.KeyCode -eq 'P') {
            $_.Handled = $true; $_.SuppressKeyPress = $true
            $menuTests.Show([Windows.Forms.Cursor]::Position)
        }
    })
$btnJoinFriend.add_Click({ Show-FriendsMenu })
$btnPause.add_Click({ Set-FollowPaused (-not $script:followPaused) })
$btnLeave.add_Click({ Exit-Group })

# ---------------- refresco automatico ----------------
# Sin contar minutos: la lista se actualiza cuando tiene sentido. Al volver a la ventana (si lo que ves
# tiene más de 2 min) y apenas salís de una partida o sala (lo avisa el vigía de Steam).
$script:searchedAt = @{ servers = [datetime]::MinValue; lobbies = [datetime]::MinValue }
function Invoke-AutoRefresh([string]$why, [int]$minAgeSec = 120) {
    if (-not $chkAuto.Checked -or -not $btnSearch.Enabled -or $Screenshot) { return }
    if (((Get-Date) - $script:searchedAt[$script:view]).TotalSeconds -lt [math]::Max(20, $minAgeSec)) { return }
    Write-AppLog "Actualizo la lista ($why)"
    $btnSearch.PerformClick()
}
$form.add_Activated({ Invoke-AutoRefresh 'volviste a la ventana' })
# ---------------- actualizaciones ----------------
# Al abrir la app: si hay version nueva firmada, se instala sola y se ofrece reiniciar.
$form.Text = (L "Queue 4 Dead  ·  por EzChe")
$script:updatedTo = 0
# -Manual: lo pidió el usuario desde los ajustes (se instala aunque esté apagado "Actualizarse sola" y avisa el resultado)
function Request-Update([switch]$Manual) {
    if ($Screenshot -or -not $updateBase) { return }
    if ($script:updatedTo) { if ($Manual) { $status.Text = ((L "Ya se instaló la versión {0}: reiniciá la app para usarla.") -f $($script:updatedTo)) }; return }
    if (-not $Manual -and $settings.AutoUpdate -eq $false) { return }
    if ($Manual) { $status.Text = (L "Buscando actualizaciones...") }
    $script:updateManual = [bool]$Manual
    Start-Async 'update' {
        param($base, $key, $ver, $dir, $allowed)
        Install-Update $base $key $ver $dir $allowed
    } @($updateBase, $updatePublicKey, $AppVersion, $here, [string[]]$updateFiles) {
        param($res, $err)
        if ($err) { if ($script:updateManual) { $status.Text = ((L "No pude buscar actualizaciones: {0}") -f $err) }; return }   # sin internet o GitHub caído
        $u = Get-First $res
        if (-not $u) { if ($script:updateManual) { $status.Text = ((L "Estás en la última versión (v{0}).") -f $AppVersion) }; return }
        $script:updatedTo = $u.Version
        $btnRestart.Text = ((L "Reiniciar para usar la v{0}") -f $($u.Version))
        $btnRestart.Visible = $true
        [System.Media.SystemSounds]::Asterisk.Play()
        $status.Text = ((L "Se instaló la versión {0}") -f $($u.Version)) + $(if ($u.Notes) { ": $($u.Notes)" } else { '.' }) + (L " Reiniciá cuando quieras.")
    }
}
function Restart-App {
    $env:L4D2_RESTART = '1'   # la nueva espera a que esta se cierre (si no, se cerraría por "ya hay una abierta")
    Start-Process -FilePath powershell.exe -ArgumentList '-NoProfile', '-WindowStyle', 'Hidden', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $here 'finder.ps1')`"" -WorkingDirectory $here -WindowStyle Hidden
    $form.Close()
}
$btnRestart.add_Click({ Restart-App })


# ---------------- arranque y cierre ----------------
$form.add_Shown({
        if (-not (Test-Path (Join-Path $mapDir 'c1.png'))) {
            # Primera vez: extraer las imagenes en segundo plano; las tarjetas se completan al terminar
            Start-Async 'maps' { param($dir) $g = Find-L4D2Path; if ($g) { Export-MapImages $g $dir } else { -1 } } @($mapDir) {
                param($res, $err)
                $script:imgCache = @{}
                Show-Rows
            }
        }
        if (-not (Test-Path (Join-Path $mapDir 'ui_logo.png')) -or -not (Test-Path (Join-Path $mapDir 'spinner_9.png'))) {
            # El arte de la interfaz (spinner, logo, fondo) sale del juego, una sola vez
            Start-Async 'uiart' { param($dir) $g = Find-L4D2Path; if ($g) { Export-UiArt $g $dir } else { 0 } } @($mapDir) {
                param($res, $err)
                $fr = @(Get-SpinnerFrames)
                if ($fr.Count) { $script:spinFrames = $fr; $script:spinIdx = 0 }
                Update-HeaderArt
                Update-AppIcon
            }
        }
        Update-FriendList
        Update-Group
        # Addons instalados: que mapas trae cada uno (para la imagen de los mapas custom)
        Start-Async 'addons' { param($known) $g = Find-L4D2Path; if ($g) { Get-InstalledAddonMaps $g $known } } @(, $script:customIx.Addons) {
            param($res, $err)
            $a = Get-First $res
            if ($a -is [hashtable]) { Update-AddonMaps $a; $script:imgCache = @{}; Show-Rows }
        }
        Update-FollowButtons
        Start-FriendsWatcher
        Request-Update
        Set-View $script:view   # busca enseguida (ni salas ni servers necesitan API key)
        if ($btnSearch.Enabled -and $null -eq $script:results[$script:view]) {
            if ($script:groupLeader) { $status.Text = ((L "Estás en el grupo de {0}.") -f $(Get-FriendName $script:groupLeader)) }
            else { $status.Text = (L "Para jugar con un amigo: 'Unirse a un amigo'.") }
        }
    })
$form.add_FormClosing({
        $refocusTimer.Stop(); $gameTimer.Stop(); $confirmTimer.Stop(); $reconnectTimer.Stop(); $failCheck.Stop()
        if ($script:slotWatch) { $script:slotWatch.Stop() }
        if ($script:groupStream) { $script:groupStream.Stop() }
        if ($script:friendsWatcher) { $script:friendsWatcher.EnableRaisingEvents = $false }
        # El vigía borra tus datos de la app del estado de Steam (si no, con el juego abierto tus amigos te
        # seguirían viendo en el grupo) y se cierra. Si no termina enseguida, se lo corta.
        if ($script:watch) {
            $wp = $script:watch.Proc
            try { if (Send-WatcherCommand 'QUIT') { [void]$wp.WaitForExit(2000) } } catch {}
            try { if (-not $wp.HasExited) { $wp.Kill() } } catch {}
        }
        Write-AppLog '=== App cerrada'
        $pumpTimer.Stop(); $whereTimer.Stop()
        $settings.Share = $chkShare.Checked
        # Al volver a abrir la app seguís en el mismo grupo
        $settings.FollowSteamId = $script:groupLeader
        $settings.SteamFollow = [bool]$script:groupLeader
        $settings.AutoRefresh = $chkAuto.Checked
        $settings.Campaigns = @(Get-SelectedCampaigns)
        $settings.IncludeFriendsOnly = $chkFriendsOnly.Checked
        $settings.IncludeMutations = $chkMutation.Checked
        $settings.PreferIdeal = $chkIdeal.Checked
        $settings.SortMode = $script:sortMode
        $settings.ModeFilter = @(Get-Picked $pickMode)
        $settings.HostFilter = @(Get-Picked $pickHost)
        $settings.View = $script:view
        $settings.Party = [int]$numParty.Value
        $settings.MaxPing = [int]$numPing.Value
        if (-not $Screenshot) { Save-Settings $settings }   # las capturas de prueba no tocan la config
    })

# Un error en la ventana queda anotado en eventos.log (con la línea) en vez de quedar solo en un cartel
if (-not $Screenshot) {
    [Windows.Forms.Application]::add_ThreadException({
            param($s, $e)
            $ex = $e.Exception
            $where = ''
            if ($ex -is [Management.Automation.RuntimeException] -and $ex.ErrorRecord.InvocationInfo) {
                $ii = $ex.ErrorRecord.InvocationInfo; $where = " @ línea $($ii.ScriptLineNumber): $($ii.Line.Trim())"
            }
            Write-AppLog "ERROR: $($ex.GetType().Name): $($ex.Message)$where"
            Write-AppLog "  $(($ex.StackTrace -split "`n" | Select-Object -First 6) -join ' | ')"
            $status.Text = (L 'Ups, algo falló (quedó anotado en eventos.log): {0}') -f $ex.Message
            # Si falló al dibujarse, WinForms deja el control con una cruz roja para siempre: que se vuelva a dibujar
            if ("$($ex.StackTrace)" -like '*PaintWithErrorHandling*') { [void]$form.BeginInvoke([Action] { Repair-PaintError }) }
        })
}

# Un error de dibujo de GDI+ suele ser pasajero: limpiar la marca de error y redibujar (hasta 5 veces por minuto,
# para no quedar en un bucle si falla siempre)
$script:paintFixes = New-Object Collections.Generic.List[datetime]
function Repair-PaintError {
    $now = Get-Date
    for ($i = $script:paintFixes.Count - 1; $i -ge 0; $i--) { if (($now - $script:paintFixes[$i]).TotalSeconds -gt 60) { $script:paintFixes.RemoveAt($i) } }
    if ($script:paintFixes.Count -ge 5) { return }
    $script:paintFixes.Add($now)
    $fl = [Reflection.BindingFlags]'NonPublic, Instance'
    $get = [Windows.Forms.Control].GetMethod('GetState', $fl, $null, [type[]]@([int]), $null)
    $set = [Windows.Forms.Control].GetMethod('SetState', $fl, $null, [type[]]@([int], [bool]), $null)
    if (-not $get -or -not $set) { return }
    $todo = New-Object Collections.Stack
    $todo.Push($form)
    while ($todo.Count) {
        $c = $todo.Pop()
        if ($get.Invoke($c, @(0x400000))) {   # STATE_EXCEPTIONWHILEPAINTING
            $set.Invoke($c, @(0x400000, $false)); $c.Invalidate()
            Write-AppLog "Redibujando $($c.GetType().Name) que había fallado al dibujarse."
        }
        foreach ($k in $c.Controls) { $todo.Push($k) }
    }
}

# Pruebas sin tocar el grupo real: L4D2_TEST_NOGROUP=1 no escribe tu estado de Steam, no usa ntfy ni
# guarda la configuración
if ($env:L4D2_TEST_NOGROUP) {
    function Update-MyPresence { }
    function Start-GroupStream { }
    function Save-Settings { }
}

if ($Screenshot) {
    # Modo prueba: busca, saca una captura de la ventana y se cierra.
    # Si algo falla, anotarlo al lado de la captura en vez de quedar trabado en un cartel de error.
    [Windows.Forms.Application]::add_ThreadException({
            param($s, $e)
            [IO.File]::AppendAllText("$Screenshot.error.txt", "$($e.Exception)`r`n")
            $form.Close()
        })
    $watchdog = New-Object Windows.Forms.Timer
    $watchdog.Interval = 60000
    $watchdog.add_Tick({
            $this.Stop()
            [IO.File]::AppendAllText("$Screenshot.error.txt", "Tiempo agotado. Ocupados: $(($script:busy.Keys | Where-Object { $script:busy[$_] }) -join ', ')  boton=$($btnSearch.Enabled)`r`n")
            $form.Close()
        })
    $watchdog.Start()
    $form.add_Shown({
            # Prueba del grupo sin tocar a nadie: L4D2_FAKE_PARTY=1 arma un grupo con tus 2 primeros amigos
            # (el primero de líder, vos siguiéndolo) y saca también una captura del menú de amigos
            # Prueba de "Dónde están": L4D2_FAKE_WHERE=1 arma un grupo con 2 amigos y finge que vos y el
            # líder están en un server oficial real y el otro en una sala de espera
            if ($env:L4D2_FAKE_WHERE) {
                $fakeW = New-Object Windows.Forms.Timer
                $fakeW.Interval = 2500
                $fakeW.add_Tick({
                        if (-not $script:friendByHash.Count) { return }
                        $this.Stop()
                        $fr = @($script:friendByHash.Values | Where-Object { [string]$_.SteamId -ne $script:me } | Sort-Object Name | Select-Object -First 2)
                        $script:groupLeader = [string]$fr[0].SteamId
                        $script:partyMap = @{ $fr[0].Hash = ''; $fr[1].Hash = $fr[0].Hash }
                        $script:groupKey = $null; Update-Group; Update-FollowButtons
                        $srv = if ($env:L4D2_FAKE_WHERE -match ':') { $env:L4D2_FAKE_WHERE } else { '155.133.244.69:27015' }
                        $script:steamNow = ('{"me":{"server":"' + $srv + '","lobby":"111","playing":true},"friends":[' +
                            '{"id":"' + $fr[0].SteamId + '","name":"x","server":"' + $srv + '","lobby":"111"},' +
                            '{"id":"' + $fr[1].SteamId + '","name":"y","server":"","lobby":"222"}],' +
                            '"lobbies":{"111":{"campaign":"L4D2C1","chapter":"2","state":"game","players":"7","slots":"8","access":"public","server":"official","mode":"versus","title":"","ws":"0"},' +
                            '"222":{"campaign":"L4D2C5","chapter":"1","state":"lobby","players":"3","slots":"8","access":"friends","server":"listen","mode":"versus","title":"","ws":"0"}}}') | ConvertFrom-Json
                        Update-Where
                    })
                $fakeW.Start()
            }
            if ($env:L4D2_FAKE_PARTY) {
                $fake = New-Object Windows.Forms.Timer
                $fake.Interval = 2500
                $fake.add_Tick({
                        if (-not $script:friendByHash.Count) { return }
                        $this.Stop()
                        $fr = @($script:friendByHash.Values | Where-Object { [string]$_.SteamId -ne $script:me } | Sort-Object Name | Select-Object -First 3)
                        $script:groupLeader = [string]$fr[0].SteamId
                        $script:partyMap = @{ $fr[0].Hash = ''; $fr[1].Hash = $fr[0].Hash; $fr[2].Hash = '' }
                        $script:groupKey = $null; Update-Group; Update-FollowButtons
                        Show-FriendsMenu
                        $menuShot = New-Object Windows.Forms.Timer
                        $menuShot.Interval = 600
                        $menuShot.add_Tick({
                                $this.Stop()
                                $r = [Drawing.Rectangle]::Union($form.Bounds, $menuFriends.Bounds)
                                $bmp = New-Object Drawing.Bitmap($r.Width, $r.Height)
                                $g = [Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($r.Location, [Drawing.Point]::Empty, $r.Size); $g.Dispose()
                                $bmp.Save("$Screenshot.menu.png", [Drawing.Imaging.ImageFormat]::Png)
                                $menuFriends.Close()
                            })
                        $menuShot.Start()
                    })
                $fake.Start()
            }
            # Prueba de "quedé afuera de la sala": L4D2_FAKE_SLOT=ip:puerto (un server real con lugar). Simula un
            # líder ahí con la sala 999 y que te mandé a esa sala hace 10 s sin que entraras. Las órdenes NO se
            # ejecutan: se anotan en <captura>.slot.txt (junto con lo que la app va decidiendo).
            if ($env:L4D2_FAKE_SLOT) {
                $script:slotLog = "$Screenshot.slot.txt"
                function script:Invoke-FollowCommand([string]$url) { [IO.File]::AppendAllText($script:slotLog, "$(Get-Date -Format HH:mm:ss.fff) ORDEN (no ejecutada): $url`r`n"); if ($url -match '^steam://joinlobby/550/(\d+)') { $script:lobbyJoinTo = $Matches[1]; $script:lobbyJoinAt = Get-Date }; if ($url -like 'steam://connect/*') { $script:connectTo = $url.Substring(16); $script:connectAt = Get-Date } }
                $script:groupLeader = '76561190000000001'; $script:followPaused = $false
                $script:steamNow = ('{"me":{"server":"","lobby":"","playing":true},"friends":[{"id":"76561190000000001","name":"lider","server":"' + $env:L4D2_FAKE_SLOT + '","lobby":"999"}],"lobbies":{}}') | ConvertFrom-Json
                $script:lobbyJoinTo = '999'; $script:lobbyJoinAt = (Get-Date).AddSeconds(-10); $script:followLobby = '999'; $script:leaderState = "$($env:L4D2_FAKE_SLOT)|999"
                Invoke-FollowCheck
                [IO.File]::AppendAllText($script:slotLog, "$(Get-Date -Format HH:mm:ss.fff) decisión: esperando=$($script:waitingSlot) sala=$($script:slotLobby) estado='$($status.Text)'`r`n")
            }
            # Prueba del aviso al instante: L4D2_FAKE_GO=1. Simula que seguís a un líder que está en el server
            # 1.2.3.4:27015, llega su aviso "voy a la sala 777" y Steam tarda en mostrarlo. Órdenes a <captura>.go.txt
            # Prueba del grupo por el estado de Steam: L4D2_FAKE_PARTY=1. Llegan datos inventados del vigía
            # (amigos con y sin la app, cadenas, canales) y se anota cómo queda el grupo en <captura>.party.txt
            if ($env:L4D2_FAKE_PARTY) {
                $script:slotLog = "$Screenshot.party.txt"
                function script:Invoke-FollowCommand([string]$url) { }
                $note = { param($t) [IO.File]::AppendAllText($script:slotLog, "$t`r`n   -> grupo=[$((@($script:groupData) | ForEach-Object { "$($_.Name)$(if ($_.Leader) { '(líder)' })" }) -join ', ')] son=$($script:groupCount) canal='$($script:groupChannel)' publico: q4d_f='$(if ($script:groupLeader) { Get-SidHash $script:groupLeader })' q4d_ch='$(if ($script:groupLeader) { $script:groupChannel } else { $script:myChannel })'`r`n", [Text.Encoding]::UTF8) }
                if (-not $script:me) { $script:me = '76561190000000010' }
                $ana = '76561190000000011'; $beto = '76561190000000012'; $caro = '76561190000000013'
                $script:friendByHash = @{}
                foreach ($p in @(@($ana, 'Ana'), @($beto, 'Beto'), @($caro, 'Caro'))) { $script:friendByHash[(Get-SidHash $p[0])] = [pscustomobject]@{ SteamId = $p[0]; Name = $p[1] } }
                $chCaro = 'q4d-' + ('c' * 32); $chAna = 'q4d-' + ('a' * 32)
                $fr = { param($id, $name, $f, $ch) '{"id":"' + $id + '","name":"' + $name + '","server":"","lobby":"","go":"","f":"' + $f + '","ch":"' + $ch + '"}' }
                $line = { param($list) '{"me":{"server":"","lobby":"","playing":true},"friends":[' + ($list -join ',') + '],"lobbies":{}}' }
                $script:watch = @{ Proc = $null }   # "juego abierto"
                $mh = Get-SidHash $script:me
                Receive-WatchLine (& $line @((& $fr $ana 'Ana' $mh $chAna), (& $fr $beto 'Beto' '' ''), (& $fr $caro 'Caro' '' $chCaro)))
                & $note '1) Soy líder. Ana me sigue; Beto juega SIN la app; Caro tiene la app y está sola. Esperado: Vos(líder) + Ana = 2, sin canal'
                Receive-WatchLine (& $line @((& $fr $ana 'Ana' $mh $chAna), (& $fr $beto 'Beto' (Get-SidHash $ana) $chAna), (& $fr $caro 'Caro' '' $chCaro)))
                & $note '2) Beto abre la app y sigue a Ana (que me sigue a mí). Esperado: Vos(líder) + Ana + Beto = 3'
                Join-Friend $caro
                & $note "3) Me uno a Caro. Esperado: Caro(líder) + Vos + los que me seguían (Ana y Beto) = 4 y escucho el canal de Caro (ccc...)"
                Receive-WatchLine (& $line @((& $fr $ana 'Ana' $mh $chAna), (& $fr $beto 'Beto' (Get-SidHash $ana) $chAna), (& $fr $caro 'Caro' '' $chCaro)))
                & $note '4) Ana y Beto todavía me siguen a mí (sus apps lo cambian solas al ver que me fui): todos cuelgan de Caro = 4'
                Receive-WatchLine (& $line @((& $fr $beto 'Beto' (Get-SidHash $ana) $chAna), (& $fr $caro 'Caro' '' $chCaro)))
                & $note '5) Ana cierra la app (sus datos desaparecen). Esperado: Caro(líder) + Vos = 2 (Beto seguía a Ana: queda en otro grupo)'
                Receive-WatchLine (& $line @((& $fr $beto 'Beto' (Get-SidHash $ana) $chAna)))
                & $note '6) Caro cierra el juego un momento (no figura). Esperado: sigo con Caro y conservo su canal'
                Exit-Group
                & $note '7) Salgo del grupo. Esperado: solo (Beto sigue a Ana, que no está), sin canal, publico mi canal propio'
                $script:watch = $null
            }
            if ($env:L4D2_FAKE_GO) {
                $script:slotLog = "$Screenshot.go.txt"
                function script:Invoke-FollowCommand([string]$url) { [IO.File]::AppendAllText($script:slotLog, "$(Get-Date -Format HH:mm:ss.fff) ORDEN (no ejecutada): $url`r`n"); if ($url -match '^steam://joinlobby/550/(\d+)') { $script:lobbyJoinTo = $Matches[1]; $script:lobbyJoinAt = Get-Date } }
                $note = { param($t) [IO.File]::AppendAllText($script:slotLog, "$(Get-Date -Format HH:mm:ss.fff) $t  | estado='$($status.Text)'`r`n") }
                $lid = '76561190000000001'
                $script:groupLeader = $lid; $script:followPaused = $false
                $old = '{"me":{"server":"","lobby":"","playing":true},"friends":[{"id":"' + $lid + '","name":"lider","server":"1.2.3.4:27015","lobby":"555"}],"lobbies":{}}'
                $script:steamNow = $old | ConvertFrom-Json; $script:joinedServer = '1.2.3.4:27015'; $script:followLobby = '555'; $script:leaderState = '1.2.3.4:27015|555'
                $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
                Receive-GroupLine ('{"id":"viejo1","event":"message","time":' + ($now - 300) + ',"message":"{\"h\":\"' + (Get-SidHash $lid) + '\",\"f\":\"\",\"go\":\"lobby:111\"}"}')
                & $note 'aviso VIEJO (5 min) recibido: no debe hacer nada'
                Receive-GroupLine ('{"id":"malo1","event":"message","time":' + $now + ',"message":"{\"h\":\"' + (Get-SidHash $lid) + '\",\"f\":\"\",\"go\":\"lobby:1;calc\"}"}')
                & $note 'aviso con destino raro recibido: no debe hacer nada'
                Receive-GroupLine ('{"id":"bueno1","event":"message","time":' + $now + ',"message":"{\"h\":\"' + (Get-SidHash $lid) + '\",\"f\":\"\",\"go\":\"lobby:777\"}"}')
                & $note 'aviso bueno recibido: debe haber UNA orden a la sala 777'
                Invoke-FollowCheck
                & $note 'Steam todavía muestra al líder en el server viejo: no debe mandar nada'
                Receive-GroupLine ('{"id":"bueno1","event":"message","time":' + $now + ',"message":"{\"h\":\"' + (Get-SidHash $lid) + '\",\"f\":\"\",\"go\":\"lobby:777\"}"}')
                & $note 'mismo aviso repetido: no debe repetir la orden'
                $script:steamNow = ('{"me":{"server":"","lobby":"777","playing":true},"friends":[{"id":"' + $lid + '","name":"lider","server":"","lobby":"777"}],"lobbies":{}}') | ConvertFrom-Json
                Invoke-FollowCheck
                & $note "Steam ya muestra al líder en la sala 777 y a vos también: nada que hacer (goTarget='$($script:goTarget)')"
            }
            # Captura extra a mitad de la busqueda (para ver el spinner)
            $mid = New-Object Windows.Forms.Timer
            $mid.Interval = if ($env:L4D2_SHOT_MID) { [int]$env:L4D2_SHOT_MID } else { 4000 }   # ms (para ver la lista llenándose)
            $mid.add_Tick({
                    $this.Stop()
                    # Prueba de marcar: L4D2_FAKE_MARK=1 marca la 3ª tarjeta oficial que haya (como un clic)
                    if ($env:L4D2_FAKE_MARK) {
                        $pick = @($list.Controls | Where-Object { $_ -is [L4dCard] -and $_.Tag -and $_.Tag.Valve }) | Select-Object -Skip 2 -First 1
                        if ($pick) { [IO.File]::AppendAllText("$Screenshot.mark.txt", "marcado: $($pick.Tag.Addr) pendiente=$($pick.Tag.Pending)`r`n"); Switch-Mark ([string]$pick.Tag.Addr) }
                    }
                    $bmp = New-Object Drawing.Bitmap($form.Width, $form.Height)
                    $form.DrawToBitmap($bmp, (New-Object Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
                    $bmp.Save("$Screenshot.cargando.png", [Drawing.Imaging.ImageFormat]::Png)
                })
            $mid.Start()
            $shot = New-Object Windows.Forms.Timer
            $shot.Interval = 500
            $shot.add_Tick({
                    if (-not $btnSearch.Enabled -or $partyTimer.Enabled -or $script:busy['wsimg'] -or $script:busy['addons'] -or $script:busy['group'] -or $script:busy['avatars'] -or $script:busy['friends']) { return }   # esperar a que termine todo
                    $this.Stop()
                    $bmp = New-Object Drawing.Bitmap($form.Width, $form.Height)
                    $form.DrawToBitmap($bmp, (New-Object Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
                    $bmp.Save($Screenshot, [Drawing.Imaging.ImageFormat]::Png)
                    # Pruebas: L4D2_SHOT_MENU=1 abre el menú de Apoyar, lo dibuja aparte y anota qué opciones tienen los menús
                    if ($env:L4D2_SHOT_MENU) {
                        Show-ChipMenu $btnSupport $menuSupport -Up
                        for ($i = 0; $i -lt 10; $i++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 25 }
                        $mb = New-Object Drawing.Bitmap($menuSupport.Width, $menuSupport.Height)
                        $menuSupport.DrawToBitmap($mb, (New-Object Drawing.Rectangle(0, 0, $menuSupport.Width, $menuSupport.Height)))
                        $mb.Save("$Screenshot.menu.png", [Drawing.Imaging.ImageFormat]::Png)
                        $dump = foreach ($m in $menuGear, $menuSupport) { @($m.Items | ForEach-Object { "$($_.Text) | visible=$($_.Visible)" }) + '---' }
                        $dump += "apoyar: $($btnSupport.Bounds) dentro de $($statusRight.Bounds); menú $($menuSupport.Bounds); botón en pantalla $($btnSupport.PointToScreen([Drawing.Point]::Empty))"
                        [IO.File]::WriteAllText("$Screenshot.menu.txt", ($dump -join "`r`n"), (New-Object Text.UTF8Encoding $true))
                        $menuSupport.Close()
                    }
                    # Pruebas: L4D2_SHOT_REPORT=1 dibuja la ventana de reportar (con un texto de ejemplo) y guarda
                    # el JSON que se mandaría, sin mandarlo
                    # L4D2_SHOT_CONDEBUG=1: dibuja la ventana de activar el aviso al instante (=off: la de desactivar)
                    if ($env:L4D2_SHOT_CONDEBUG) {
                        $cd = New-CondebugDialog ($env:L4D2_SHOT_CONDEBUG -ne 'off')
                        $cd.StartPosition = 'Manual'; $cd.Location = New-Object Drawing.Point(-3000, 0); $cd.Show()
                        for ($i = 0; $i -lt 10; $i++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 25 }
                        $cb = New-Object Drawing.Bitmap($cd.Width, $cd.Height)
                        $cd.DrawToBitmap($cb, (New-Object Drawing.Rectangle(0, 0, $cd.Width, $cd.Height)))
                        $cb.Save("$Screenshot.condebug.png", [Drawing.Imaging.ImageFormat]::Png)
                        $cd.Close(); $cd.Dispose()
                    }
                    if ($env:L4D2_SHOT_REPORT) {
                        $rd = New-ReportDialog
                        $rd.Tag.Box.Text = 'Mi amigo no entró solo cuando se liberó un lugar: tuvo que entrar a mano.'
                        $rd.StartPosition = 'Manual'; $rd.Location = New-Object Drawing.Point(-3000, 0); $rd.Show()
                        for ($i = 0; $i -lt 10; $i++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 25 }
                        $rb = New-Object Drawing.Bitmap($rd.Width, $rd.Height)
                        $rd.DrawToBitmap($rb, (New-Object Drawing.Rectangle(0, 0, $rd.Width, $rd.Height)))
                        $rb.Save("$Screenshot.report.png", [Drawing.Imaging.ImageFormat]::Png)
                        [IO.File]::WriteAllText("$Screenshot.report.json", (New-ReportJson $rd.Tag.Box.Text $true), (New-Object Text.UTF8Encoding($false)))
                        $rd.Close(); $rd.Dispose()
                        # L4D2_SHOT_REPORT=send: además lo manda (a L4D2_REPORT_URL) y anota cómo terminó
                        if ($env:L4D2_SHOT_REPORT -eq 'send') {
                            Send-Report (New-ReportJson 'Prueba de envío desde la app: Líder, ñ, áéíóú' $true)
                            for ($i = 0; $i -lt 400 -and $script:busy['report']; $i++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
                            [IO.File]::WriteAllText("$Screenshot.report.result.txt", "estado: $($status.Text)`r`npendiente guardado: $(Test-Path $reportPendingFile)", (New-Object Text.UTF8Encoding($true)))
                        }
                    }
                    $form.Close()
                })
            $shot.Start()
        })
}
[void]$form.ShowDialog()
# Cerrar el proceso del todo (que no quede nada esperando de fondo)
try { $pool.Close() } catch {}
[Environment]::Exit(0)
