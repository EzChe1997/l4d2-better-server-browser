# lobbies.ps1 - pide a Steam la lista de salas de espera (lobbies) publicas de L4D2.
# La Web API de Steam no lista lobbies: solo se puede desde un programa conectado al cliente de
# Steam como si fuera el juego. Para eso usa el steam_api.dll del propio L4D2 (32 bits), asi que
# corre con el PowerShell de 32 bits (finder.ps1 lo lanza solo):
#   C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe -File lobbies.ps1 -Dll <ruta> -Filter 'Game:mode=versus,Game:state=lobby'
# Salida: JSON por stdout, una lista de lobbies con todos sus datos (+ _id, _members, _limit, _owner, _near).
param(
    [Parameter(Mandatory)][string]$Dll,
    [string[]]$Filter = @(),
    [int]$Slots = 1,
    [string]$Distance = '1,3',   # 1 = region cercana, 2 = lejos, 3 = todo el mundo (en orden)
    [string]$AppId = '550',
    [string[]]$ExtraFilter = @(),   # un pedido mas, mundial y sin minimo de lugares (p. ej. salas custom)
    # Varios pedidos sueltos en una sola corrida: "distancia|lugares|k=v,k=v;distancia|lugares|k=v..."
    # (reemplaza a Filter/Slots/Distance/ExtraFilter). Cada lobby trae _pass con el numero de pedido.
    # Un cuarto campo opcional "|k=v,k=v^k=v..." son pedidos mas chicos que se hacen si ese llega a 50.
    [string]$Passes = '',
    [switch]$Dump,
    [switch]$Watch,          # modo vigia (ver abajo)
    [switch]$Servers,        # lista de servers de internet (ver abajo)
    [switch]$StreamList,     # con -Servers: una direccion por linea apenas llega
    [string]$ServerFilter = 'gamedir=left4dead2,empty=1,notfull=1,gametagsand=versus',
    [switch]$RpTest,        # prueba de rich presence (ver abajo)
    [ValidateSet('write', 'read')][string]$RpMode = 'read',
    [string]$RpLog = '',
    [int]$ParentPid = 0
)

$ErrorActionPreference = 'Stop'
if ([IntPtr]::Size -ne 4) { throw 'Hay que correrlo con PowerShell de 32 bits' }
$env:SteamAppId = $AppId
$env:SteamGameId = $AppId

# -RpTest: prueba de "rich presence" (un dato propio de la app en tu estado de Steam, que ven tus amigos).
# Solo para pruebas: lo abre la app con Ctrl+Shift+P en una consola visible. -RpMode write (el que escribe)
# o read (el amigo que lee), -RpLog = archivo donde queda todo anotado. Se cierra con Q.
if ($RpTest) {
    try { $host.UI.RawUI.WindowTitle = 'Queue 4 Dead - prueba de Steam' } catch {}
    if (-not (Get-Process left4dead2 -ErrorAction SilentlyContinue)) {
        Write-Host 'AbrÃ­ L4D2 primero: la prueba tiene que ser con el juego abierto.' -ForegroundColor Yellow
        Write-Host 'ApretÃ¡ Enter para cerrar.'; [void](Read-Host); exit 1
    }
    if (-not $RpLog) { $RpLog = Join-Path $PSScriptRoot 'prueba-steam.log' }
    Write-Host ($(if ($RpMode -eq 'write') { 'Prueba de Steam: ESCRIBIR (el que lidera).' } else { 'Prueba de Steam: LEER (el amigo).' })) -ForegroundColor Cyan
    Write-Host 'Dejala abierta mientras jugÃ¡s. Q (con esta ventana al frente) la termina; M marca un momento.' -ForegroundColor Cyan
    Write-Host ''
    Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;
using System.Diagnostics;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class RpTest {
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string p);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr h, string n);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_Init();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_Void();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_Iface();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong D_SteamId(IntPtr self);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_Count(IntPtr self, int flags);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong D_ByIndex(IntPtr self, int i, int flags);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_Game(IntPtr self, ulong id, IntPtr info);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_Name(IntPtr self, ulong id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_SetRp(IntPtr self, IntPtr key, IntPtr val);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_GetRp(IntPtr self, ulong id, IntPtr key);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_RpCount(IntPtr self, ulong id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_RpKey(IntPtr self, ulong id, int i);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_ReqRp(IntPtr self, ulong id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_Pipe();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_PipeVoid(int pipe);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_NextCb(int pipe, IntPtr msg);

    const string KEY = "bdv_test";
    static IntPtr h;
    static StreamWriter logw;
    static T F<T>(string n) where T : class {
        IntPtr p = GetProcAddress(h, n);
        if (p == IntPtr.Zero) throw new Exception("falta " + n + " en steam_api.dll");
        return Marshal.GetDelegateForFunctionPointer(p, typeof(T)) as T;
    }
    static string Utf8(IntPtr p) {
        if (p == IntPtr.Zero) return "";
        int len = 0; while (Marshal.ReadByte(p, len) != 0 && len < 1024) len++;
        byte[] buf = new byte[len]; Marshal.Copy(p, buf, 0, len);
        return Encoding.UTF8.GetString(buf);
    }
    static IntPtr Str(string s) {
        byte[] b = Encoding.UTF8.GetBytes(s + "\0");
        IntPtr p = Marshal.AllocHGlobal(b.Length); Marshal.Copy(b, 0, p, b.Length); return p;
    }
    static void Log(string s, ConsoleColor c) {
        string line = DateTime.Now.ToString("HH:mm:ss.fff") + "  " + s;
        Console.ForegroundColor = c; Console.WriteLine(line); Console.ResetColor();
        logw.WriteLine(line); logw.Flush();
    }
    static long NowMs() { return (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalMilliseconds; }
    static bool QuitPressed() {
        try {
            while (Console.KeyAvailable) {
                var k = Console.ReadKey(true).Key;
                if (k == ConsoleKey.Q) return true;
                if (k == ConsoleKey.M) Log("===== MARCA (tocaste M) =====", ConsoleColor.Magenta);
            }
        } catch { }
        return false;
    }

    static IntPtr fr;
    static D_GetRp getRp; static D_RpCount rpCount; static D_RpKey rpKey;
    static SortedDictionary<string, string> Snapshot(ulong id) {
        var d = new SortedDictionary<string, string>();
        int n = rpCount(fr, id);
        for (int i = 0; i < n; i++) {
            string k = Utf8(rpKey(fr, id, i));
            IntPtr kp = Str(k);
            try { d[k] = Utf8(getRp(fr, id, kp)); } finally { Marshal.FreeHGlobal(kp); }
        }
        return d;
    }
    static string Show(SortedDictionary<string, string> d) {
        if (d.Count == 0) return "(vacio)";
        var sb = new StringBuilder();
        foreach (var kv in d) sb.Append(sb.Length > 0 ? " | " : "").Append(kv.Key).Append('=').Append(kv.Value);
        return sb.ToString();
    }
    static void Diff(string who, SortedDictionary<string, string> a, SortedDictionary<string, string> b) {
        foreach (var kv in b) {
            string old;
            if (!a.TryGetValue(kv.Key, out old)) Log(who + " + " + kv.Key + " = " + kv.Value, ConsoleColor.Gray);
            else if (old != kv.Value) Log(who + " ~ " + kv.Key + " = " + kv.Value + "   (antes: " + old + ")", ConsoleColor.Gray);
        }
        foreach (var kv in a) if (!b.ContainsKey(kv.Key)) Log(who + " - " + kv.Key + " (se borro)", kv.Key == KEY ? ConsoleColor.Red : ConsoleColor.Gray);
    }

    public static void Run(string dll, string mode, int every, int seconds, bool keep, string logPath) {
        logw = new StreamWriter(logPath, true, new UTF8Encoding(false));
        logw.WriteLine(""); logw.WriteLine("===== " + DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + " modo " + mode + " =====");
        h = LoadLibraryW(dll);
        if (h == IntPtr.Zero) throw new Exception("no pude cargar " + dll);
        F<D_Void>("SteamAPI_ManualDispatch_Init")();
        if (!F<D_Init>("SteamAPI_Init")()) throw new Exception("No me pude conectar a Steam (tiene que estar abierto)");
        var shutdown = F<D_Void>("SteamAPI_Shutdown");
        try {
            int pipe = F<D_Pipe>("SteamAPI_GetHSteamPipe")();
            var runFrame = F<D_PipeVoid>("SteamAPI_ManualDispatch_RunFrame");
            var nextCb = F<D_NextCb>("SteamAPI_ManualDispatch_GetNextCallback");
            var freeCb = F<D_PipeVoid>("SteamAPI_ManualDispatch_FreeLastCallback");
            IntPtr cbMsg = Marshal.AllocHGlobal(32);
            fr = F<D_Iface>("SteamAPI_SteamFriends_v017")();
            IntPtr us = F<D_Iface>("SteamAPI_SteamUser_v021")();
            ulong me = F<D_SteamId>("SteamAPI_ISteamUser_GetSteamID")(us);
            var name = F<D_Name>("SteamAPI_ISteamFriends_GetFriendPersonaName");
            var setRp = F<D_SetRp>("SteamAPI_ISteamFriends_SetRichPresence");
            getRp = F<D_GetRp>("SteamAPI_ISteamFriends_GetFriendRichPresence");
            rpCount = F<D_RpCount>("SteamAPI_ISteamFriends_GetFriendRichPresenceKeyCount");
            rpKey = F<D_RpKey>("SteamAPI_ISteamFriends_GetFriendRichPresenceKeyByIndex");
            var reqRp = F<D_ReqRp>("SteamAPI_ISteamFriends_RequestFriendRichPresence");
            var count = F<D_Count>("SteamAPI_ISteamFriends_GetFriendCount");
            var byIdx = F<D_ByIndex>("SteamAPI_ISteamFriends_GetFriendByIndex");
            var game = F<D_Game>("SteamAPI_ISteamFriends_GetFriendGamePlayed");
            IntPtr info = Marshal.AllocHGlobal(32);
            Func<ulong, bool> inL4d = (id) => {
                for (int k = 0; k < 32; k++) Marshal.WriteByte(info, k, 0);
                return game(fr, id, info) && ((ulong)Marshal.ReadInt64(info, 0) & 0xFFFFFF) == 550;
            };
            Log("Conectado a Steam como " + Utf8(name(fr, me)) + ". Q para salir, M para marcar un momento.", ConsoleColor.Cyan);
            DateTime end = DateTime.Now.AddSeconds(seconds);

            if (mode == "write") {
                var before = Snapshot(me);
                Log("Tu estado ANTES de escribir (lo que pone el juego): " + Show(before), ConsoleColor.Cyan);
                IntPtr kp = Str(KEY);
                int n = 0, wipes = 0;
                DateTime lastSet = DateTime.MinValue;
                var prev = before;
                bool wiped = false;
                string lastWhere = null;
                DateTime lastReq = DateTime.MinValue;
                while (DateTime.Now < end && !QuitPressed()) {
                    runFrame(pipe);
                    while (nextCb(pipe, cbMsg)) {
                        if (Marshal.ReadInt32(cbMsg, 4) == 336) {   // FriendRichPresenceUpdate_t { uint64 steamId; uint32 appId }
                            IntPtr prm = Marshal.ReadIntPtr(cbMsg, 8);
                            if (prm != IntPtr.Zero && (ulong)Marshal.ReadInt64(prm, 0) == me)
                                Log("Steam mando tu estado de nuevo: " + Show(Snapshot(me)), ConsoleColor.DarkCyan);
                        }
                        freeCb(pipe);
                    }
                    // Pedirle a Steam tu propio estado cada 10 s, por si lo que leemos es una copia vieja
                    if ((DateTime.Now - lastReq).TotalSeconds >= 10) { reqRp(fr, me); lastReq = DateTime.Now; }
                    // Donde estas segun Steam (lo mismo que usa la app para seguir): asi se ve si el juego cambio de sala/partida
                    string w = "afuera";
                    for (int k = 0; k < 32; k++) Marshal.WriteByte(info, k, 0);
                    if (game(fr, me, info)) {
                        uint ip = (uint)Marshal.ReadInt32(info, 8);
                        ulong lob = (ulong)Marshal.ReadInt64(info, 16);
                        w = "server " + (ip == 0 ? "-" : ((ip >> 24) & 255) + "." + ((ip >> 16) & 255) + "." + ((ip >> 8) & 255) + "." + (ip & 255) + ":" + (ushort)Marshal.ReadInt16(info, 12))
                            + ", sala " + (lob == 0 ? "-" : lob.ToString());
                    }
                    if (w != lastWhere) { Log("Donde estas: " + w, ConsoleColor.Yellow); lastWhere = w; }
                    if ((DateTime.Now - lastSet).TotalSeconds >= every || (wiped && keep)) {
                        string val = "t=" + NowMs() + ";n=" + (++n);
                        IntPtr vp = Str(val);
                        bool ok;
                        try { ok = setRp(fr, kp, vp); } finally { Marshal.FreeHGlobal(vp); }
                        Log((wiped ? "REESCRIBO " : "Escribo ") + KEY + " = " + val + (ok ? "  (Steam lo acepto)" : "  (Steam lo RECHAZO)"), ok ? ConsoleColor.Green : ConsoleColor.Red);
                        lastSet = DateTime.Now; wiped = false;
                    }
                    var now = Snapshot(me);
                    Diff("[yo]", prev, now);
                    if (prev.ContainsKey(KEY) && !now.ContainsKey(KEY)) { wipes++; wiped = true; Log("El dato se borro (vez " + wipes + ")", ConsoleColor.Red); }
                    prev = now;
                    System.Threading.Thread.Sleep(250);
                }
                Log("Fin. Veces que se borro el dato: " + wipes + ". Estado final: " + Show(prev), ConsoleColor.Cyan);
            } else {
                var known = new Dictionary<ulong, SortedDictionary<string, string>>();
                var names = new Dictionary<ulong, string>();
                DateTime lastScan = DateTime.MinValue;
                while (DateTime.Now < end && !QuitPressed()) {
                    bool cbRp = false;
                    runFrame(pipe);
                    while (nextCb(pipe, cbMsg)) {
                        if (Marshal.ReadInt32(cbMsg, 4) == 336) cbRp = true;   // FriendRichPresenceUpdate_t
                        freeCb(pipe);
                    }
                    if ((DateTime.Now - lastScan).TotalSeconds >= 5) {
                        lastScan = DateTime.Now;
                        int fc = count(fr, 4);
                        for (int i = 0; i < fc; i++) {
                            ulong id = byIdx(fr, i, 4);
                            if (!inL4d(id) || known.ContainsKey(id)) continue;
                            names[id] = Utf8(name(fr, id));
                            reqRp(fr, id);
                            known[id] = new SortedDictionary<string, string>();
                            Log("Amigo jugando L4D2: " + names[id] + " (pido su estado)", ConsoleColor.Cyan);
                        }
                        if (known.Count == 0 && lastScan.Second < 5) Log("Ningun amigo con L4D2 abierto todavia...", ConsoleColor.DarkGray);
                    }
                    foreach (var id in new List<ulong>(known.Keys)) {
                        var now = Snapshot(id);
                        string oldV, newV;
                        known[id].TryGetValue(KEY, out oldV); now.TryGetValue(KEY, out newV);
                        Diff("[" + names[id] + "]", known[id], now);
                        if (newV != null && newV != oldV && newV.StartsWith("t=")) {
                            long t; string ts = newV.Substring(2).Split(';')[0];
                            if (long.TryParse(ts, out t))
                                Log("  -> LLEGO el dato de " + names[id] + ": demora " + (NowMs() - t) + " ms" + (cbRp ? " (con aviso de Steam)" : ""), ConsoleColor.Green);
                        }
                        known[id] = now;
                    }
                    System.Threading.Thread.Sleep(100);
                }
                Log("Fin.", ConsoleColor.Cyan);
            }
        } finally { shutdown(); logw.Close(); }
    }
}
"@
    try { [RpTest]::Run($Dll, $RpMode, 20, 1800, ($RpMode -eq 'write'), $RpLog) } catch {
        $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }
        Write-Host "ERROR: $($e.Message)" -ForegroundColor Red
    }
    Write-Host ''
    Write-Host "Listo. El resultado quedÃ³ en: $RpLog" -ForegroundColor Green
    try { Start-Process explorer.exe "/select,`"$RpLog`"" } catch {}
    Write-Host 'MandÃ¡ ese archivo a quien te pidiÃ³ la prueba. ApretÃ¡ Enter para cerrar.'
    [void](Read-Host)
    exit 0
}
# -Watch: queda corriendo y cada 1 s mira en el cliente de Steam (sin internet ni API key) en que server
# y lobby de L4D2 estan tus amigos y vos. Escribe una linea JSON cuando algo cambia (y cada 10 s).
# Se cierra solo cuando se cierra el juego o la app que lo lanzo: mientras corre, Steam lo cuenta como
# parte de L4D2, asi que no tiene que quedar vivo sin el juego.
if ($Watch) {
    Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Diagnostics;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class L4dWatch {
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string p);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr h, string n);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_Init();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_Void();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_Iface();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_Count(IntPtr self, int flags);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong D_ByIndex(IntPtr self, int i, int flags);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_Game(IntPtr self, ulong id, IntPtr info);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_Name(IntPtr self, ulong id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong D_SteamId(IntPtr self);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_Pipe();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_PipeVoid(int pipe);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_NextCb(int pipe, IntPtr msg);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_ReqLobby(IntPtr self, ulong lobby);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_LobbyData(IntPtr self, ulong lobby, [MarshalAs(UnmanagedType.LPStr)] string key);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_SetRp(IntPtr self, [MarshalAs(UnmanagedType.LPStr)] string key, [MarshalAs(UnmanagedType.LPStr)] string val);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_GetRp(IntPtr self, ulong id, [MarshalAs(UnmanagedType.LPStr)] string key);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_ReqRp(IntPtr self, ulong id);
    // PRUEBA (v18): mensajes directos entre las apps por la red P2P de Steam (ISteamNetworkingMessages),
    // sin ningún servidor de por medio. Si algo falla, solo se apaga esto: el vigía sigue igual.
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_IdClear(IntPtr id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_IdSet(IntPtr id, ulong sid);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong D_IdGet(IntPtr id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_Send(IntPtr self, IntPtr id, IntPtr data, uint size, int flags, int channel);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_Recv(IntPtr self, int channel, IntPtr outMsgs, int max);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_Accept(IntPtr self, IntPtr id);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_Release(IntPtr msg);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_Relay(IntPtr self);
    const int P2P_CHANNEL = 7;   // canal propio de la app (el juego no lo usa)
    // Dato propio de la app en tu estado de Steam ("rich presence", solo lo ven tus amigos): adónde vas al tocar
    // Unirme ("lobby:<id>|<hora ms>" o "connect:<ip:puerto>|<hora ms>"). La app se lo pide al vigía por stdin.
    const string GO_KEY = "bdv_go";
    static IntPtr h;
    static T F<T>(string n) where T : class {
        IntPtr p = GetProcAddress(h, n);
        if (p == IntPtr.Zero) throw new Exception("falta " + n + " en steam_api.dll");
        return Marshal.GetDelegateForFunctionPointer(p, typeof(T)) as T;
    }
    static string Esc(string s) {
        var sb = new StringBuilder();
        foreach (char c in s) {
            if (c == '"' || c == '\\') sb.Append('\\').Append(c);
            else if (c < 32) sb.Append(' ');
            else if (c > 126) sb.Append("\\u").Append(((int)c).ToString("x4"));
            else sb.Append(c);
        }
        return sb.ToString();
    }
    static string Utf8(IntPtr p) {
        if (p == IntPtr.Zero) return "";
        int len = 0; while (Marshal.ReadByte(p, len) != 0 && len < 512) len++;
        byte[] buf = new byte[len]; Marshal.Copy(p, buf, 0, len);
        return Encoding.UTF8.GetString(buf);
    }
    static bool Alive(int pid) {
        try { var p = Process.GetProcessById(pid); return !p.HasExited; } catch { return false; }
    }
    static bool GameRunning() { return Process.GetProcessesByName("left4dead2").Length > 0; }

    public static void Run(string dll, int parentPid) {
        h = LoadLibraryW(dll);
        if (h == IntPtr.Zero) throw new Exception("no pude cargar " + dll);
        // Avisos de Steam a mano (sin RunCallbacks): asi nos enteramos al instante cuando un amigo cambia
        // de juego, server o sala (PersonaStateChange_t), en vez de preguntar cada tanto.
        F<D_Void>("SteamAPI_ManualDispatch_Init")();
        if (!F<D_Init>("SteamAPI_Init")()) throw new Exception("No me pude conectar a Steam");
        var shutdown = F<D_Void>("SteamAPI_Shutdown");
        try {
            int pipe = F<D_Pipe>("SteamAPI_GetHSteamPipe")();
            var runFrame = F<D_PipeVoid>("SteamAPI_ManualDispatch_RunFrame");
            var nextCb = F<D_NextCb>("SteamAPI_ManualDispatch_GetNextCallback");
            var freeCb = F<D_PipeVoid>("SteamAPI_ManualDispatch_FreeLastCallback");
            IntPtr cbMsg = Marshal.AllocHGlobal(32);   // CallbackMsg_t { int user; int id; byte* param; int size }
            IntPtr fr = F<D_Iface>("SteamAPI_SteamFriends_v017")();
            IntPtr us = F<D_Iface>("SteamAPI_SteamUser_v021")();
            var count = F<D_Count>("SteamAPI_ISteamFriends_GetFriendCount");
            var byIdx = F<D_ByIndex>("SteamAPI_ISteamFriends_GetFriendByIndex");
            var game = F<D_Game>("SteamAPI_ISteamFriends_GetFriendGamePlayed");
            var name = F<D_Name>("SteamAPI_ISteamFriends_GetFriendPersonaName");
            ulong me = F<D_SteamId>("SteamAPI_ISteamUser_GetSteamID")(us);
            // Datos de las salas donde están vos y tus amigos (campaña, capítulo, jugadores, pública/amigos):
            // Steam avisa al instante cuando cambian (LobbyDataUpdate_t) si estás adentro; las otras se piden cada 30 s.
            IntPtr mm = F<D_Iface>("SteamAPI_SteamMatchmaking_v009")();
            var reqLobby = F<D_ReqLobby>("SteamAPI_ISteamMatchmaking_RequestLobbyData");
            var lobbyData = F<D_LobbyData>("SteamAPI_ISteamMatchmaking_GetLobbyData");
            var seenLobbies = new List<ulong>();
            var askedAt = new Dictionary<ulong, DateTime>();
            IntPtr info = Marshal.AllocHGlobal(32);
            var setRp = F<D_SetRp>("SteamAPI_ISteamFriends_SetRichPresence");
            var getRp = F<D_GetRp>("SteamAPI_ISteamFriends_GetFriendRichPresence");
            var reqRp = F<D_ReqRp>("SteamAPI_ISteamFriends_RequestFriendRichPresence");
            var rpAsked = new HashSet<ulong>();
            bool rpWritten = false;
            // P2P de Steam (prueba): mensajes "P2PMSG:<steamid del que lo mandó>|<texto>" hacia la app
            IntPtr nm = IntPtr.Zero, ident = IntPtr.Zero, msgArr = IntPtr.Zero;
            D_IdClear idClear = null; D_IdSet idSet = null; D_IdGet idGet = null; D_Send p2pSend = null;
            D_Recv p2pRecv = null; D_Accept p2pAccept = null; D_Release msgRelease = null;
            try {
                nm = F<D_Iface>("SteamAPI_SteamNetworkingMessages_SteamAPI_v002")();
                idClear = F<D_IdClear>("SteamAPI_SteamNetworkingIdentity_Clear");
                idSet = F<D_IdSet>("SteamAPI_SteamNetworkingIdentity_SetSteamID64");
                idGet = F<D_IdGet>("SteamAPI_SteamNetworkingIdentity_GetSteamID64");
                p2pSend = F<D_Send>("SteamAPI_ISteamNetworkingMessages_SendMessageToUser");
                p2pRecv = F<D_Recv>("SteamAPI_ISteamNetworkingMessages_ReceiveMessagesOnChannel");
                p2pAccept = F<D_Accept>("SteamAPI_ISteamNetworkingMessages_AcceptSessionWithUser");
                msgRelease = F<D_Release>("SteamAPI_SteamNetworkingMessage_t_Release");
                if (nm == IntPtr.Zero) throw new Exception("Steam no dio la interfaz de mensajes");
                ident = Marshal.AllocHGlobal(256);   // SteamNetworkingIdentity (136 bytes)
                msgArr = Marshal.AllocHGlobal(IntPtr.Size * 16);
                IntPtr nu = F<D_Iface>("SteamAPI_SteamNetworkingUtils_SteamAPI_v004")();
                if (nu != IntPtr.Zero) F<D_Relay>("SteamAPI_ISteamNetworkingUtils_InitRelayNetworkAccess")(nu);   // prepara la red de Valve de antemano
                Console.Out.WriteLine("P2PREADY"); Console.Out.Flush();
            } catch (Exception ex) {
                nm = IntPtr.Zero;
                Console.Out.WriteLine("P2PERR:" + Esc(ex.Message)); Console.Out.Flush();
            }
            // Órdenes de la app (una por línea): "RP <valor>" escribe adónde vas; "RP" solo lo borra.
            var cmds = new System.Collections.Concurrent.ConcurrentQueue<string>();
            var reader = new System.Threading.Thread(() => {
                try { string l; while ((l = Console.In.ReadLine()) != null) cmds.Enqueue(l); } catch { }
            });
            reader.IsBackground = true; reader.Start();
            // FriendGameInfo_t: uint64 gameId, uint32 ip, uint16 port, uint16 queryPort, uint64 lobby
            Func<ulong, string> where = (id) => {
                for (int k = 0; k < 32; k++) Marshal.WriteByte(info, k, 0);
                if (!game(fr, id, info)) return null;
                ulong gid = (ulong)Marshal.ReadInt64(info, 0);
                if ((gid & 0xFFFFFF) != 550) return null;
                uint ip = (uint)Marshal.ReadInt32(info, 8);
                int port = (ushort)Marshal.ReadInt16(info, 12);
                ulong lobby = (ulong)Marshal.ReadInt64(info, 16);
                if (lobby != 0 && !seenLobbies.Contains(lobby)) seenLobbies.Add(lobby);
                string srv = ip == 0 ? "" : ((ip >> 24) & 255) + "." + ((ip >> 16) & 255) + "." + ((ip >> 8) & 255) + "." + (ip & 255) + ":" + port;
                string go = "";
                if (id != me) {
                    if (!rpAsked.Contains(id)) { rpAsked.Add(id); reqRp(fr, id); }
                    go = Utf8(getRp(fr, id, GO_KEY));
                }
                return "\"server\":\"" + srv + "\",\"lobby\":\"" + (lobby == 0 ? "" : lobby.ToString()) + "\",\"go\":\"" + Esc(go) + "\"";
            };
            string last = null;
            DateTime lastCheck = DateTime.MinValue, lastAlive = DateTime.MinValue, noGameSince = DateTime.MaxValue;
            while (true) {
                bool changed = false;
                string cmd;
                while (cmds.TryDequeue(out cmd)) {
                    // "P2P <steamid> <texto>": mandar un mensaje directo a un amigo
                    if (cmd.StartsWith("P2P ")) {
                        if (nm == IntPtr.Zero) continue;
                        try {
                            string[] parts = cmd.Split(new[] { ' ' }, 3);
                            ulong to; if (parts.Length < 3 || !ulong.TryParse(parts[1], out to) || parts[2].Length > 300) continue;
                            byte[] data = Encoding.UTF8.GetBytes(parts[2]);
                            IntPtr buf = Marshal.AllocHGlobal(data.Length);
                            Marshal.Copy(data, 0, buf, data.Length);
                            idClear(ident); idSet(ident, to);
                            int res = p2pSend(nm, ident, buf, (uint)data.Length, 8 | 32, P2P_CHANNEL);   // confiable + reabre la sesión si se cortó
                            Marshal.FreeHGlobal(buf);
                            if (res != 1) { Console.Out.WriteLine("P2PSENDFAIL:" + to + ":" + res); Console.Out.Flush(); }
                        } catch (Exception ex) { Console.Out.WriteLine("P2PERR:" + Esc(ex.Message)); Console.Out.Flush(); }
                        continue;
                    }
                    if (cmd != "RP" && !cmd.StartsWith("RP ")) continue;
                    string val = cmd.Length > 3 ? cmd.Substring(3).Trim() : "";
                    if (val.Length > 200) continue;
                    bool ok = setRp(fr, GO_KEY, val);
                    rpWritten = rpWritten || val != "";
                    Console.Out.WriteLine("RPSET:" + (ok ? "ok" : "fallo") + ":" + Esc(val)); Console.Out.Flush();
                }
                runFrame(pipe);
                while (nextCb(pipe, cbMsg)) {
                    int cbId = Marshal.ReadInt32(cbMsg, 4);
                    // PersonaStateChange_t, LobbyDataUpdate_t, FriendRichPresenceUpdate_t
                    if (cbId == 304 || cbId == 505 || cbId == 336) changed = true;
                    // SteamNetworkingMessagesSessionRequest_t: un amigo quiere mandarnos mensajes P2P. Se acepta
                    // solo si es amigo tuyo (la app no recibe nada de desconocidos).
                    if (cbId == 1251 && nm != IntPtr.Zero) {
                        try {
                            IntPtr prm = Marshal.ReadIntPtr(cbMsg, 8);
                            ulong from = idGet(prm);
                            bool friend = false;
                            int nf = count(fr, 4);
                            for (int i = 0; i < nf && !friend; i++) friend = byIdx(fr, i, 4) == from;
                            bool ok = friend && p2pAccept(nm, prm);
                            Console.Out.WriteLine("P2PSESSION:" + from + ":" + (friend ? (ok ? "aceptada" : "no se pudo aceptar") : "rechazada (no es amigo)")); Console.Out.Flush();
                        } catch (Exception ex) { Console.Out.WriteLine("P2PERR:" + Esc(ex.Message)); Console.Out.Flush(); }
                    }
                    if (cbId == 1252) { Console.Out.WriteLine("P2PSESSIONFAIL"); Console.Out.Flush(); }   // SteamNetworkingMessagesSessionFailed_t
                    freeCb(pipe);
                }
                // Mensajes P2P que llegaron (se revisa en cada vuelta, cada 50 ms)
                if (nm != IntPtr.Zero) {
                    try {
                        int got = p2pRecv(nm, P2P_CHANNEL, msgArr, 16);
                        for (int i = 0; i < got; i++) {
                            IntPtr m = Marshal.ReadIntPtr(msgArr, i * IntPtr.Size);
                            // SteamNetworkingMessage_t: m_pData (0), m_cbSize (4), m_conn (8), m_identityPeer (16 con
                            // alineación de 8; 12 si no). Se prueba 16 y, si no da un SteamID, 12.
                            IntPtr data = Marshal.ReadIntPtr(m, 0);
                            int size = Marshal.ReadInt32(m, 4);
                            ulong from = idGet(m + 16);
                            if ((from >> 52) != 0x011) from = idGet(m + 12);
                            string text = "";
                            if (data != IntPtr.Zero && size > 0 && size <= 300) {
                                byte[] b = new byte[size]; Marshal.Copy(data, b, 0, size);
                                text = Encoding.UTF8.GetString(b);
                            }
                            msgRelease(m);
                            Console.Out.WriteLine("P2PMSG:" + from + "|" + Esc(text)); Console.Out.Flush();
                        }
                    } catch (Exception ex) { nm = IntPtr.Zero; Console.Out.WriteLine("P2PERR:" + Esc(ex.Message)); Console.Out.Flush(); }
                }
                // Por las dudas (avisos que Steam no manda, p. ej. algunos cambios de sala) se revisa igual cada 2 s
                if (!changed && (DateTime.Now - lastCheck).TotalMilliseconds < 2000) { System.Threading.Thread.Sleep(50); continue; }
                lastCheck = DateTime.Now;
                if ((DateTime.Now - lastAlive).TotalSeconds >= 1) {
                    lastAlive = DateTime.Now;
                    if (parentPid > 0 && !Alive(parentPid)) break;
                    if (GameRunning()) noGameSince = DateTime.MaxValue;
                    else if (noGameSince == DateTime.MaxValue) noGameSince = DateTime.Now;
                    else if ((DateTime.Now - noGameSince).TotalSeconds > 5) break;
                }
                var sb = new StringBuilder();
                seenLobbies.Clear();
                string mine = where(me);
                sb.Append("{\"me\":{").Append(mine ?? "\"server\":\"\",\"lobby\":\"\"").Append(",\"playing\":").Append(mine != null ? "true" : "false").Append("},\"friends\":[");
                int n = count(fr, 4), added = 0;
                for (int i = 0; i < n; i++) {
                    ulong id = byIdx(fr, i, 4);
                    string w = where(id);
                    if (w == null) continue;
                    if (added++ > 0) sb.Append(',');
                    sb.Append("{\"id\":\"").Append(id).Append("\",\"name\":\"").Append(Esc(Utf8(name(fr, id)))).Append("\",").Append(w).Append('}');
                }
                sb.Append("],\"lobbies\":{");
                int nl = 0;
                foreach (ulong lid in seenLobbies) {
                    DateTime at;
                    if (!askedAt.TryGetValue(lid, out at) || (DateTime.Now - at).TotalSeconds > 30) { reqLobby(mm, lid); askedAt[lid] = DateTime.Now; }
                    string camp = Utf8(lobbyData(mm, lid, "Game:campaign"));
                    if (camp == "") continue;
                    if (nl++ > 0) sb.Append(',');
                    sb.Append('"').Append(lid).Append("\":{\"campaign\":\"").Append(Esc(camp)).Append('"');
                    string[,] keys = { { "chapter", "Game:chapter" }, { "state", "Game:state" }, { "title", "Game:MissionInfo:DisplayTitle" },
                        { "ws", "Game:MissionInfo:workshopid" }, { "players", "Members:numPlayers" }, { "slots", "Members:numSlots" },
                        { "access", "System:access" }, { "server", "Options:server" }, { "mode", "Game:mode" } };
                    for (int k = 0; k < keys.GetLength(0); k++)
                        sb.Append(",\"").Append(keys[k, 0]).Append("\":\"").Append(Esc(Utf8(lobbyData(mm, lid, keys[k, 1])))).Append('"');
                    sb.Append('}');
                }
                sb.Append("}}");
                string line = sb.ToString();
                if (line != last) {   // solo cuando algo cambia
                    Console.Out.WriteLine(line); Console.Out.Flush();
                    last = line;
                }
            }
            // El dato queda guardado en Steam aunque el vigía se cierre: borrarlo para que nadie siga un aviso viejo
            if (rpWritten) { setRp(fr, GO_KEY, ""); runFrame(pipe); System.Threading.Thread.Sleep(300); }
        } finally { shutdown(); }
    }
}
"@
    try { [L4dWatch]::Run($Dll, $ParentPid) } catch {
        $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }
        [Console]::Out.WriteLine("ERROR: $($e.Message)")
        exit 1
    }
    exit 0
}

# -Servers: la lista de servers de internet del juego (lo mismo que el navegador de servidores de L4D2),
# pedida al cliente de Steam: no necesita API key. Solo se usan las direcciones (Steam las da enseguida);
# el ping y los jugadores los mide finder.ps1. Salida: JSON con "ip:puerto_de_consulta".
if ($Servers) {
    Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class L4dServerList {
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string p);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr h, string n);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_Init();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_Void();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_Iface();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_Req(IntPtr self, uint app, IntPtr filters, uint n, IntPtr resp);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_Count(IntPtr self, IntPtr req);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_Details(IntPtr self, IntPtr req, int i);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_Req1(IntPtr self, IntPtr req);
    // ISteamMatchmakingServerListResponse: objeto C++ con 3 metodos virtuales (thiscall en 32 bits)
    [UnmanagedFunctionPointer(CallingConvention.ThisCall)] delegate void D_Resp(IntPtr self, IntPtr req, int i);
    static IntPtr h;
    static D_Resp onOk, onFail, onDone;   // referencias vivas mientras Steam las pueda llamar
    static bool complete;
    static T F<T>(string n) where T : class {
        IntPtr p = GetProcAddress(h, n);
        if (p == IntPtr.Zero) throw new Exception("falta " + n + " en steam_api.dll");
        return Marshal.GetDelegateForFunctionPointer(p, typeof(T)) as T;
    }
    public static List<string> Fetch(string dll, string filterSpec, int timeoutMs) { return Fetch(dll, filterSpec, timeoutMs, null); }
    // onAddr: se llama con cada direccion apenas Steam la da (para ir midiendo el ping sin esperar la lista entera)
    public static List<string> Fetch(string dll, string filterSpec, int timeoutMs, Action<string> onAddr) {
        h = LoadLibraryW(dll);
        if (h == IntPtr.Zero) throw new Exception("no pude cargar " + dll);
        if (!F<D_Init>("SteamAPI_Init")()) throw new Exception("No me pude conectar a Steam: tiene que estar abierto y con tu cuenta iniciada.");
        var shutdown = F<D_Void>("SteamAPI_Shutdown");
        try {
            var run = F<D_Void>("SteamAPI_RunCallbacks");
            IntPtr mms = F<D_Iface>("SteamAPI_SteamMatchmakingServers_v002")();
            if (mms == IntPtr.Zero) throw new Exception("interfaz de servidores de Steam no disponible");
            var request = F<D_Req>("SteamAPI_ISteamMatchmakingServers_RequestInternetServerList");
            var count = F<D_Count>("SteamAPI_ISteamMatchmakingServers_GetServerCount");
            var details = F<D_Details>("SteamAPI_ISteamMatchmakingServers_GetServerDetails");
            var cancel = F<D_Req1>("SteamAPI_ISteamMatchmakingServers_CancelQuery");
            var release = F<D_Req1>("SteamAPI_ISteamMatchmakingServers_ReleaseRequest");

            onOk = (s, r, i) => { }; onFail = (s, r, i) => { }; onDone = (s, r, i) => { complete = true; };
            IntPtr vt = Marshal.AllocHGlobal(3 * IntPtr.Size);
            Marshal.WriteIntPtr(vt, 0, Marshal.GetFunctionPointerForDelegate(onOk));
            Marshal.WriteIntPtr(vt, IntPtr.Size, Marshal.GetFunctionPointerForDelegate(onFail));
            Marshal.WriteIntPtr(vt, 2 * IntPtr.Size, Marshal.GetFunctionPointerForDelegate(onDone));
            IntPtr resp = Marshal.AllocHGlobal(IntPtr.Size);
            Marshal.WriteIntPtr(resp, vt);

            // Filtros: MatchMakingKeyValuePair_t { char key[256]; char value[256]; } contiguos, y un puntero a ellos
            var pairs = new List<string[]>();
            foreach (var kv in filterSpec.Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries)) {
                int eq = kv.IndexOf('=');
                if (eq > 0) pairs.Add(new[] { kv.Substring(0, eq), kv.Substring(eq + 1) });
            }
            IntPtr block = Marshal.AllocHGlobal(512 * Math.Max(1, pairs.Count));
            for (int z = 0; z < 512 * Math.Max(1, pairs.Count); z++) Marshal.WriteByte(block, z, 0);
            for (int k = 0; k < pairs.Count; k++) {
                byte[] a = Encoding.ASCII.GetBytes(pairs[k][0]); Marshal.Copy(a, 0, block + 512 * k, Math.Min(255, a.Length));
                byte[] v = Encoding.ASCII.GetBytes(pairs[k][1]); Marshal.Copy(v, 0, block + 512 * k + 256, Math.Min(255, v.Length));
            }
            IntPtr filters = Marshal.AllocHGlobal(IntPtr.Size);
            Marshal.WriteIntPtr(filters, block);

            IntPtr req = request(mms, 550, filters, (uint)pairs.Count, resp);
            if (req == IntPtr.Zero) throw new Exception("Steam rechazo el pedido de servidores");
            // La lista de direcciones llega de una (a veces en tandas): esperar a que deje de crecer.
            // No hace falta que Steam termine de consultar cada server: eso lo hace finder.ps1 mas rapido.
            var t0 = DateTime.Now; var lastChange = DateTime.Now; int last = -1;
            var list = new List<string>();
            var seen = new HashSet<string>();
            int emitted = 0;
            while (true) {
                run();
                System.Threading.Thread.Sleep(100);
                int n = count(mms, req);
                for (; emitted < n; emitted++) {
                    string a = Addr(details(mms, req, emitted));
                    if (a != null && seen.Add(a)) { list.Add(a); if (onAddr != null) onAddr(a); }
                }
                if (n != last) { last = n; lastChange = DateTime.Now; }
                double el = (DateTime.Now - t0).TotalMilliseconds;
                if (complete) break;
                if (n > 0 && (DateTime.Now - lastChange).TotalMilliseconds > 1200) break;
                if (el > timeoutMs) break;
            }
            int total = count(mms, req);
            for (; emitted < total; emitted++) {
                string a = Addr(details(mms, req, emitted));
                if (a != null && seen.Add(a)) { list.Add(a); if (onAddr != null) onAddr(a); }
            }
            cancel(mms, req);
            release(mms, req);
            return list;
        } finally { shutdown(); }
    }
    // gameserveritem_t: servernetadr_t { uint16 puerto de juego; uint16 puerto de consulta; uint32 ip }
    static string Addr(IntPtr p) {
        if (p == IntPtr.Zero) return null;
        int qport = (ushort)Marshal.ReadInt16(p, 2);
        uint ip = (uint)Marshal.ReadInt32(p, 4);
        if (ip == 0 || qport == 0) return null;
        return ((ip >> 24) & 255) + "." + ((ip >> 16) & 255) + "." + ((ip >> 8) & 255) + "." + (ip & 255) + ":" + qport;
    }
}
"@
    if ($StreamList) {
        # Una direccion por linea apenas llega (y "END" al final): finder.ps1 va midiendo mientras tanto
        try {
            $out = [Console]::Out
            [void][L4dServerList]::Fetch($Dll, $ServerFilter, 12000, [Action[string]] { param($a) $out.WriteLine($a); $out.Flush() })
            $out.WriteLine('END'); $out.Flush()
        } catch {
            $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }
            [Console]::Out.WriteLine("ERROR: $($e.Message)")
            exit 1
        }
        exit 0
    }
    try {
        $list = [L4dServerList]::Fetch($Dll, $ServerFilter, 12000)
        [Console]::Out.Write((ConvertTo-Json -InputObject @($list) -Compress))
    } catch {
        $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }
        [Console]::Out.Write("ERROR: $($e.Message)")
        exit 1
    }
    exit 0
}

if (-not ('L4dLobbies2' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
using System.Collections.Generic;

public static class L4dLobbies2 {
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string path);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr h, string name);

    // Los bool de la API de Steam son de 1 byte: hay que marshallearlos como I1
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_Init();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_Void();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr D_Iface();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong D_Call(IntPtr self);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_StrFilter(IntPtr self, string key, string val, int cmp);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void D_IntArg(IntPtr self, int v);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_IsDone(IntPtr self, ulong call, [MarshalAs(UnmanagedType.I1)] out bool failed);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_Result(IntPtr self, ulong call, IntPtr buf, int size, int cb, [MarshalAs(UnmanagedType.I1)] out bool failed);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong D_ByIndex(IntPtr self, int i);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int D_LobbyInt(IntPtr self, ulong lobby);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong D_LobbyId(IntPtr self, ulong lobby);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool D_DataByIndex(IntPtr self, ulong lobby, int i, StringBuilder key, int ks, StringBuilder val, int vs);

    static IntPtr h;
    static T F<T>(string name) where T : class {
        IntPtr p = GetProcAddress(h, name);
        if (p == IntPtr.Zero) throw new Exception("falta " + name + " en steam_api.dll");
        return Marshal.GetDelegateForFunctionPointer(p, typeof(T)) as T;
    }

    // Un pedido por elemento: filtros "k=v,k=v", distancia, minimo de lugares y etiqueta (near/far/extra)
    // passSplit: si un pedido llega al tope de 50 (puede haber mas), en su lugar se hacen estos otros
    // pedidos mas chicos ("k=v,k=v^k=v,k=v"). Un filtro "k!=v" es "distinto de".
    public static List<Dictionary<string, string>> Fetch(string dll, string[] passFiltersIn, int[] passDistIn, int[] passSlotsIn, string[] passTagsIn, string[] passSplitIn, int timeoutMs) {
        var passFilters = new List<string>(passFiltersIn); var passDist = new List<int>(passDistIn);
        var passSlots = new List<int>(passSlotsIn); var passTags = new List<string>(passTagsIn);
        var passSplit = new List<string>(passSplitIn);
        h = LoadLibraryW(dll);
        if (h == IntPtr.Zero) throw new Exception("no pude cargar " + dll + " (error " + Marshal.GetLastWin32Error() + ")");
        if (!F<D_Init>("SteamAPI_Init")()) throw new Exception("No me pude conectar a Steam: tiene que estar abierto y con tu cuenta iniciada.");
        var shutdown = F<D_Void>("SteamAPI_Shutdown");
        try {
            IntPtr mm = F<D_Iface>("SteamAPI_SteamMatchmaking_v009")();
            IntPtr ut = F<D_Iface>("SteamAPI_SteamUtils_v010")();
            if (mm == IntPtr.Zero || ut == IntPtr.Zero) throw new Exception("interfaces de Steam no disponibles");
            var run = F<D_Void>("SteamAPI_RunCallbacks");
            var strFilter = F<D_StrFilter>("SteamAPI_ISteamMatchmaking_AddRequestLobbyListStringFilter");
            var distFilter = F<D_IntArg>("SteamAPI_ISteamMatchmaking_AddRequestLobbyListDistanceFilter");
            var countFilter = F<D_IntArg>("SteamAPI_ISteamMatchmaking_AddRequestLobbyListResultCountFilter");
            var slotFilter = F<D_IntArg>("SteamAPI_ISteamMatchmaking_AddRequestLobbyListFilterSlotsAvailable");
            var request = F<D_Call>("SteamAPI_ISteamMatchmaking_RequestLobbyList");
            var isDone = F<D_IsDone>("SteamAPI_ISteamUtils_IsAPICallCompleted");
            var result = F<D_Result>("SteamAPI_ISteamUtils_GetAPICallResult");
            var byIndex = F<D_ByIndex>("SteamAPI_ISteamMatchmaking_GetLobbyByIndex");
            var dataCount = F<D_LobbyInt>("SteamAPI_ISteamMatchmaking_GetLobbyDataCount");
            var dataByIndex = F<D_DataByIndex>("SteamAPI_ISteamMatchmaking_GetLobbyDataByIndex");
            var members = F<D_LobbyInt>("SteamAPI_ISteamMatchmaking_GetNumLobbyMembers");
            var limit = F<D_LobbyInt>("SteamAPI_ISteamMatchmaking_GetLobbyMemberLimit");
            var owner = F<D_LobbyId>("SteamAPI_ISteamMatchmaking_GetLobbyOwner");

            var list = new List<Dictionary<string, string>>();
            var seen = new HashSet<ulong>();
            for (int di = 0; di < passFilters.Count; di++) {
                // Los filtros se reinician despues de cada pedido: hay que volver a ponerlos
                distFilter(mm, passDist[di]);
                countFilter(mm, 50);
                if (passSlots[di] > 0) slotFilter(mm, passSlots[di]);
                foreach (string fl in passFilters[di].Split(new char[] { ',' }, StringSplitOptions.RemoveEmptyEntries)) {
                    int eq = fl.IndexOf('=');
                    if (eq <= 0) continue;
                    if (fl[eq - 1] == '!') strFilter(mm, fl.Substring(0, eq - 1), fl.Substring(eq + 1), 3);   // 3 = distinto de
                    else strFilter(mm, fl.Substring(0, eq), fl.Substring(eq + 1), 0);   // 0 = igual a
                }
                ulong call = request(mm);
                if (call == 0) throw new Exception("Steam rechazo el pedido de lobbies");
                bool failed;
                int waited = 0;
                while (!isDone(ut, call, out failed)) {
                    run();
                    System.Threading.Thread.Sleep(50);
                    waited += 50;
                    if (waited > timeoutMs) throw new Exception("Steam no respondio a tiempo");
                }
                uint count;
                IntPtr buf = Marshal.AllocHGlobal(16);
                try {
                    // 510 = LobbyMatchList_t { uint32 m_nLobbiesMatching }
                    if (!result(ut, call, buf, 4, 510, out failed) || failed) throw new Exception("Steam no devolvio la lista de lobbies");
                    count = (uint)Marshal.ReadInt32(buf);
                } finally { Marshal.FreeHGlobal(buf); }
                // Llegó al tope: puede haber más. Se piden las partes (las salas repetidas no se duplican).
                if (count >= 50 && !string.IsNullOrEmpty(passSplit[di])) {
                    foreach (string sub in passSplit[di].Split(new char[] { '^' }, StringSplitOptions.RemoveEmptyEntries)) {
                        passFilters.Add(sub); passDist.Add(passDist[di]); passSlots.Add(passSlots[di]); passTags.Add(passTags[di]); passSplit.Add("");
                    }
                }

                for (int i = 0; i < count; i++) {
                    ulong id = byIndex(mm, i);
                    if (id == 0 || !seen.Add(id)) continue;
                    var d = new Dictionary<string, string>();
                    d["_id"] = id.ToString();
                    d["_members"] = members(mm, id).ToString();
                    d["_limit"] = limit(mm, id).ToString();
                    d["_owner"] = owner(mm, id).ToString();
                    d["_near"] = passTags[di] == "near" ? "1" : "0";
                    d["_extra"] = passTags[di] == "extra" ? "1" : "0";
                    d["_pass"] = di.ToString();
                    int n = dataCount(mm, id);
                    for (int k = 0; k < n; k++) {
                        var key = new StringBuilder(256); var val = new StringBuilder(8192);
                        if (dataByIndex(mm, id, k, key, 256, val, 8192)) d[key.ToString()] = val.ToString();
                    }
                    list.Add(d);
                }
            }
            return list;
        } finally { shutdown(); }
    }
}
'@
}

$pf = @(); $pd = @(); $ps = @(); $pt = @(); $px = @()
if ($Passes) {
    # "distancia|lugares|filtros|partes": las partes (opcional) se piden si el pedido llega al tope de 50
    foreach ($spec in ($Passes -split ';' | Where-Object { $_.Trim() })) {
        $d, $s, $fl, $sp = $spec -split '\|', 4
        $pf += "$fl"; $pd += [int]$d; $ps += [int]$s; $pt += 'pass'; $px += "$sp"
    }
} else {
    $base = (@($Filter | ForEach-Object { $_ -split ',' } | Where-Object { $_ })) -join ','
    $first = $true
    foreach ($d in ($Distance -split ',' | Where-Object { $_ })) {
        $pf += $base; $pd += [int]$d; $ps += $Slots; $pt += $(if ($first) { 'near' } else { 'far' }); $px += ''; $first = $false
    }
    $extra = (@($ExtraFilter | ForEach-Object { $_ -split ',' } | Where-Object { $_ })) -join ','
    if ($extra) { $pf += $extra; $pd += 3; $ps += 0; $pt += 'extra'; $px += '' }   # mundial y sin minimo de lugares
}
try {
    $list = [L4dLobbies2]::Fetch($Dll, [string[]]$pf, [int[]]$pd, [int[]]$ps, [string[]]$pt, [string[]]$px, 15000)
} catch {
    $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }
    [Console]::Out.Write("ERROR: $($e.Message)")
    exit 1
}
$out = foreach ($d in $list) { $o = [ordered]@{}; foreach ($k in $d.Keys) { $o[$k] = $d[$k] }; [pscustomobject]$o }
if ($Dump) { $out | Format-List | Out-String -Width 300 }
else {
    # Todo lo que no es ASCII sale como \uXXXX: la consola lo pasaría a su página de códigos y, por ejemplo,
    # una comilla tipográfica en el nombre de un mapa custom se volvía " y rompía el JSON entero
    $json = ConvertTo-Json -InputObject @($out) -Depth 3 -Compress
    $json = [regex]::Replace($json, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
    [Console]::Out.Write($json)
}
