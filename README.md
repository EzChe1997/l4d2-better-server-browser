![Queue 4 Dead](docs/banner.png)

**English** · [Español](README.es.md)

# Queue 4 Dead

**The supercharged server browser for Left 4 Dead 2.** Find a versus game with room for your whole group, see who's already playing, and get your friends in with one click.

Free, no ads, no account needed.

> **Early Access:** Queue 4 Dead is ready to use, and I keep improving it all the time. If something breaks or you're missing a feature, tell me in [Issues](https://github.com/EzChe1997/queue-4-dead/issues). If you like it, [supporting the project](#support-the-project) helps me spend more time on it.

> **How it was made:** Queue 4 Dead was built with AI (Claude, by Anthropic). I came up with the idea, decided how every part should work and tested it a lot with my friends, but the code was written by the AI and I haven't reviewed it line by line. The code is public here, so anyone can check it. If you find something wrong, please tell me in [Issues](https://github.com/EzChe1997/queue-4-dead/issues).

![Queue 4 Dead in action](docs/screenshot-en.png)

## Download

1. Download **`queue-4-dead.zip`** from the [latest release](https://github.com/EzChe1997/queue-4-dead/releases/latest).
2. Extract it to any folder (for example, Documents).
3. Double-click **`Queue 4 Dead.bat`**. The first time, it also adds Queue 4 Dead to your Start menu.

**You need:** Windows 10 or 11, Steam open, and Left 4 Dead 2 installed. That's it.

Updates install themselves when you open the app. Every update is signed, so the app only installs versions published here.

## What it does

### Finds games that fit your group
- **Games in progress:** servers with a game already underway and room for you.
- **Lobbies:** lobbies that haven't started yet, like the ones in the game's matchmaking.
- Tell it how many you are and it only shows games with that many free slots.
- **Safe / Likely / Depends** tells you how sure you can be of ending up on the same team.
- Filters by mode (versus, realism versus, survival versus, scavenge), max ping, server type (vanilla, competitive, ZoneMod), host (Valve official, community, player-hosted) and campaign.
- Sort by best match, lowest ping or most free slots.
- Map pictures, ping, free slots, and tags like **YOU WERE HERE 10 MIN AGO** for servers you just left.

### Plays with your friends
- **Join a friend:** pick a friend and join their group. From then on, the app takes you wherever the leader goes, server or lobby.
- When the leader clicks **Join**, everyone in the group goes in at the same time.
- **Server full?** The app keeps watching it and gets you in as soon as a slot opens.
- **Pause** stops following for a while without leaving the group.

### Small things that help
- **Pin** a server so it stays at the top and isn't lost when the list refreshes.
- **Favorites** for the community servers you like.
- **Copy link** to send a server to friends who don't have the app.
- Refreshes on its own when you come back to the window or leave a game.
- English and Spanish.

## Privacy

The app works through your own Steam. There are no accounts and no servers of its own.

- **Server and lobby lists** come from Steam, the same way the game gets them.
- **Your group** goes through your Steam status ("rich presence"), which only your Steam friends can see. It is erased when you close the app.
- **When the group leader clicks Join**, the destination is also sent through [ntfy.sh](https://ntfy.sh) on a secret channel that only your group knows, so it can arrive a bit faster. If ntfy.sh is down, it still arrives through Steam. The same channel is used to tell the group when a slot opens on the leader's server.
- **If you turn on "Instant free-slot alert"** (in the gear menu), the app closes Steam, adds the `-condebug` launch option to the game and opens Steam again. This makes the game save its console to `console.log`. The app only looks there for players leaving the server, and the file never leaves your PC. Before touching Steam's settings, it saves a copy (`localconfig.vdf.q4d-copia`). You can turn it off from the same place.
- **Avatars** come from public Steam profiles, and **updates** come from this repository.
- **If you click "Report a problem" and then Send**, what you wrote is sent along with the app's log, if you leave that box checked. The log includes your Steam name, your group friends' names and the servers you joined. It goes to a private channel only I can see.

Nothing else leaves your PC. No analytics, no tracking.

## Support the project

Queue 4 Dead is free and will stay free. If it helps you, you can buy me a coffee:

- [Ko-fi](https://ko-fi.com/ezche) (in dollars, from anywhere)
- [Cafecito](https://cafecito.app/ezche) (in pesos, from Argentina)

## Contributing

If you find a bug, the easiest way is the app's **Report a problem** button: it reaches me with the log so I can look into it. Ideas and bug reports are also welcome in [Issues](https://github.com/EzChe1997/queue-4-dead/issues). Pull requests are welcome too: every change is reviewed before it's merged.

For anything else, you can write to me at [ezche.contacto@gmail.com](mailto:ezche.contacto@gmail.com).

## License

[PolyForm Noncommercial 1.0.0](LICENSE). You can use it, share it and modify it for free, but not sell it or use it for commercial purposes.

---

Fan-made tool, not affiliated with Valve. Left 4 Dead 2 is a trademark of Valve Corporation.
