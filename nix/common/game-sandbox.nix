# Runs each game in gameSandbox.games as a system user of its own (game-<name>, home /var/lib/games/<name>), in a
# private view of the system: its binds, the display and sound sockets passed to it, and controllers. X11 and the
# network are per-game options.
#
#   game-play NAME [-- ARGS...]    start a game from the desktop session, Lutris or Moonshine
#
# Lutris: a game's System options > Command prefix "game-play NAME --" runs whatever Lutris starts (umu-run, wine...)
# in the game's sandbox, with the variables passEnv allows.
#
# game-play connects to game-sandbox.socket, which starts a service per game.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) types mkOption;
  cfg = config.gameSandbox;
  session = "/run/game-sandbox";
  esc = lib.escapeShellArg;
  tmpModes = {
    "/tmp" = "1777";
    "/dev/shm" = "1777";
    "/var/tmp" = "1777";
  };

  bindType = types.submodule (
    { config, ... }:
    {
      options = {
        from = mkOption {
          type = types.str;
          description = "File or folder on the host.";
        };
        to = mkOption {
          type = types.str;
          default = config.from;
          defaultText = "from";
          description = "Where the game sees it; under one of gameSandbox.hide.";
        };
        access = mkOption {
          type = types.enum [
            "read"
            "write"
            "own"
          ];
          default = "read";
          description = ''
            read: read-only in the view, readable by the game's user (an ACL). write: writable, through an ACL for the
            game's user (rwX, inherited by new files), the owner unchanged, so the desktop user's tools keep writing it
            too. own: given to the game's user. ACLs and owners are set by systemd-tmpfiles, recursively, at boot and
            switch.
          '';
        };
      };
    }
  );

  gameType = types.submodule (
    { name, ... }:
    {
      options = {
        user = mkOption {
          type = types.str;
          default = "game-${name}";
        };
        home = mkOption {
          type = types.str;
          default = "/var/lib/games/${name}";
          description = "The game user's home: its settings, saves and caches when the game keeps them in $HOME.";
        };
        binds = mkOption {
          type = types.listOf bindType;
          default = [ ];
        };
        command = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = ''
            The program the sandbox service starts, with game-play's arguments after it. null: game-play's arguments are the
            command (Lutris's command prefix).
          '';
        };
        env = mkOption {
          type = types.attrsOf types.str;
          default = { };
          description = "Variables the game always gets.";
        };
        passEnv = mkOption {
          type = types.listOf types.str;
          default = [ ];
          example = [
            "WINE*"
            "MOONSHINE_CLIENT_*"
          ];
          description = "Variables (bash patterns) game-play may pass on from the caller's environment.";
        };
        x11 = mkOption {
          type = types.bool;
          default = false;
          description = "The caller's X server (DISPLAY, a copy of its Xauthority). Wine and Proton need it.";
        };
        network = mkOption {
          type = types.bool;
          default = false;
          description = ''
            The host's network, and its abstract Unix sockets (the X server's among them). Off: only a loopback of its
            own.
          '';
        };
        controllers = mkOption {
          type = types.bool;
          default = true;
          description = "Gamepads' event and hidraw nodes (udev ACLs). Never keyboards or mice.";
        };
      };
    }
  );

  # Root, in the sandbox service's new namespaces: stage the binds and sockets, empty the hidden places, put the binds back,
  # become the game's user.
  nsScript =
    name: g:
    let
      binds = lib.imap0 (i: b: b // { i = toString i; }) g.binds;
      passCase = if g.passEnv == [ ] then "__none__" else lib.concatStringsSep "|" g.passEnv;
      envArgs = lib.mapAttrsToList (k: v: esc "${k}=${v}") g.env;
      launch = if g.command == null then "" else esc g.command;
    in
    pkgs.writeShellScript "game-sandbox-${name}" ''
      set -euo pipefail
      PATH=${
        lib.makeBinPath [
          pkgs.util-linux
          pkgs.acl
          pkgs.coreutils
          pkgs.iproute2
        ]
      }
      wayland=$1 pulse=$2 display=$3 xauth=$4
      shift 4
      sets=()
      while [ "$1" != -- ]; do
        # Only the variables passEnv names; the rest of the caller's environment stays out.
        case "''${1%%=*}" in ${passCase}|GAME_STREAM) sets+=("$1") ;; esac
        shift
      done
      shift
      s=${session}
      user=${esc g.user}

      mount -t tmpfs -o mode=0755 game-sandbox "$s"
      mkdir "$s/stage"
      ${lib.concatMapStrings (b: ''
        if [ -d ${esc b.from} ]; then mkdir "$s/stage/${b.i}"; else touch "$s/stage/${b.i}"; fi
        mount --bind ${esc b.from} "$s/stage/${b.i}"
      '') binds}
      if [ -n "$wayland" ]; then
        touch "$s/wayland-0"
        mount --bind "$wayland" "$s/wayland-0"
        setfacl -m "u:$user:rw" "$s/wayland-0"
      fi
      if [ -n "$pulse" ]; then
        mkdir "$s/pulse"
        touch "$s/pulse/native"
        mount --bind "$pulse" "$s/pulse/native"
        setfacl -m "u:$user:rw" "$s/pulse/native"
        chown "$user:" "$s/pulse"
      fi
      x11=()
      ${lib.optionalString g.x11 ''
        n=''${display#:}
        n=''${n%%.*}
        if [ -n "$display" ] && [ -S "/tmp/.X11-unix/X$n" ]; then
          touch "$s/X$n"
          mount --bind "/tmp/.X11-unix/X$n" "$s/X$n"
          x11=(DISPLAY="$display")
          if [ -n "$xauth" ]; then
            install -m 0600 -o "$user" "$xauth" "$s/Xauthority"
            x11+=(XAUTHORITY="$s/Xauthority")
          fi
        fi
      ''}

      ${lib.concatMapStrings (d: ''
        [ -d ${esc d} ] && mount -t tmpfs -o mode=${tmpModes.${d} or "0755"} game-sandbox ${esc d}
      '') cfg.hide}
      ${lib.optionalString g.x11 ''
        if [ -e "$s/X$n" ]; then
          mkdir -p -m 1777 /tmp/.X11-unix
          touch "/tmp/.X11-unix/X$n"
          mount --bind "$s/X$n" "/tmp/.X11-unix/X$n"
          umount "$s/X$n"
          rm "$s/X$n"
        fi
      ''}
      ${lib.concatMapStrings (b: ''
        if [ -d "$s/stage/${b.i}" ]; then mkdir -p ${esc b.to}; else mkdir -p "$(dirname ${esc b.to})"; touch ${esc b.to}; fi
        mount --bind "$s/stage/${b.i}" ${esc b.to}
        ${lib.optionalString (b.access == "read") "mount -o remount,bind,ro ${esc b.to}"}
        umount "$s/stage/${b.i}"
      '') binds}
      rm -r "$s/stage"
      chown "$user:" "$s"
      chmod 0700 "$s"
      ${lib.optionalString (!g.network) "ip link set lo up"}
      # The caller's working folder is usually hidden: start in the game's home.
      cd ${esc g.home}

      exec setpriv --reuid="$user" --regid="$user" --init-groups --inh-caps=-all --no-new-privs \
        env -i HOME=${esc g.home} USER="$user" LOGNAME="$user" PATH=/run/current-system/sw/bin \
          XDG_RUNTIME_DIR="$s" WAYLAND_DISPLAY=wayland-0 PULSE_SERVER="unix:$s/pulse/native" \
          "''${x11[@]}" ${lib.concatStringsSep " " envArgs} "''${sets[@]}" \
          ${lib.optionalString (g.command != null) "${launch} "}"$@"
    '';

  socketPath = "/run/game-sandbox.sock";

  # What the service and game-play know of each game.
  configFile = pkgs.writeText "game-sandbox.json" (
    builtins.toJSON {
      inherit (cfg) desktopUser;
      games = lib.mapAttrs (n: g: {
        ns = "${nsScript n g}";
        inherit (g) network passEnv;
      }) cfg.games;
    }
  );

  # Root, one per connection on socketPath (systemd's Accept=yes): checks that the desktop user is asking, finds its
  # sockets through /proc/<pid>/root (so they are right from inside another sandbox, such as Moonshine's), starts the
  # game's namespace script with the caller's stdin/stdout/stderr, and answers its exit status. The caller gone (the
  # stream stopped, Ctrl-C), the service ends and systemd stops the game with it.
  serve = pkgs.writers.writePython3 "game-sandbox-serve" { flakeIgnore = [ "E501" ]; } ''
    import json
    import os
    import pwd
    import selectors
    import socket
    import stat
    import struct
    import subprocess
    import sys

    cfg = json.load(open(sys.argv[1]))
    conn = socket.socket(fileno=0)


    def answer(reply, code):
        try:
            conn.send(json.dumps(reply).encode())
        except OSError:
            pass
        sys.exit(code)


    def refuse(why):
        print(f"refused: {why}", file=sys.stderr)
        answer({"error": why}, 2)


    pid, uid, _ = struct.unpack("3i", conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
    if uid != pwd.getpwnam(cfg["desktopUser"]).pw_uid:
        refuse(f"uid {uid} is not {cfg['desktopUser']}")
    msg, fds, _, _ = socket.recv_fds(conn, 1 << 20, 3)
    if len(fds) != 3:
        refuse("no stdin, stdout and stderr")
    req = json.loads(msg)
    name = req.get("game", "")
    game = cfg["games"].get(name)
    if game is None:
        refuse(f"no game {name!r} ({', '.join(sorted(cfg['games']))})")
    root = f"/proc/{pid}/root"


    def theirs(path, sock):
        # A file of the caller's, seen as the caller sees it; never a link.
        if not path:
            return ""
        if not path.startswith("/"):
            refuse(f"{path}: not an absolute path")
        host = root + path
        try:
            st = os.lstat(host)
        except OSError as e:
            refuse(f"{path}: {e.strerror}")
        if stat.S_ISLNK(st.st_mode) or st.st_uid != uid:
            refuse(f"{path} is not a file of yours")
        if sock and not stat.S_ISSOCK(st.st_mode):
            refuse(f"{path} is not a socket")
        return host


    wayland = theirs(req.get("wayland", ""), True)
    pulse = theirs(req.get("pulse", ""), True)
    xauth = theirs(req.get("xauthority", ""), False)
    display = req.get("display", "")
    if display and not (display[:1] == ":" and display[1:].split(".")[0].isdigit()):
        display = ""
    sets = [s for s in req.get("sets", []) if isinstance(s, str) and "=" in s]
    args = [a for a in req.get("args", []) if isinstance(a, str)]
    print(f"{name}: for pid {pid}, {len(args)} argument(s)", file=sys.stderr)

    cmd = ["unshare", "--mount"] + ([] if game["network"] else ["--net"]) + ["--propagation", "private", "--"]
    cmd += [game["ns"], wayland, pulse, display, xauth, *sets, "--", *args]
    game_proc = subprocess.Popen(cmd, stdin=fds[0], stdout=fds[1], stderr=fds[2])
    for fd in fds:
        os.close(fd)
    sel = selectors.DefaultSelector()
    pidfd = os.pidfd_open(game_proc.pid)
    sel.register(pidfd, selectors.EVENT_READ)
    sel.register(conn, selectors.EVENT_READ)
    while True:
        for key, _ in sel.select():
            if key.fileobj == pidfd:
                rc = game_proc.wait()
                answer({"exit": rc if rc >= 0 else 128 - rc}, 0)
            elif not conn.recv(16):
                print(f"{name}: the caller is gone: stopping the game", file=sys.stderr)
                sys.exit(0)
  '';

  gamePlay = pkgs.writers.writePython3Bin "game-play" { flakeIgnore = [ "E501" ]; } ''
    # game-play NAME [-- ARGS...]: NAME (gameSandbox.games) in its sandbox, with this session's display and sound.
    import fnmatch
    import json
    import os
    import socket
    import sys

    cfg = json.load(open("${configFile}"))
    argv = sys.argv[1:]
    if not argv or argv[0].startswith("-"):
        sys.exit(f"game-play NAME [-- ARGS...]: NAME is one of {', '.join(sorted(cfg['games']))}")
    name = argv.pop(0)
    if argv[:1] == ["--"]:
        argv.pop(0)
    env = os.environ
    rt = env.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")


    def there(path):
        return path if path and os.path.exists(path) else ""


    wd = env.get("WAYLAND_DISPLAY", "wayland-0")
    wayland = there(wd if wd.startswith("/") else os.path.join(rt, wd))
    ps = env.get("PULSE_SERVER", "")
    if ps.startswith("unix:"):
        pulse = there(ps[5:])
    elif ps.startswith("/"):
        pulse = there(ps)
    else:
        pulse = "" if ps else there(os.path.join(rt, "pulse/native"))
    # Only the variables the game's passEnv names (the service checks again).
    patterns = cfg["games"].get(name, {}).get("passEnv", [])
    sets = [f"{k}={v}" for k, v in env.items() if any(fnmatch.fnmatchcase(k, p) for p in patterns)]
    if "moonshine" in ps:
        sets.append("GAME_STREAM=moonshine")
    req = {
        "game": name,
        "wayland": wayland,
        "pulse": pulse,
        "display": env.get("DISPLAY", ""),
        "xauthority": there(env.get("XAUTHORITY", "")),
        "sets": sets,
        "args": argv,
    }
    s = socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET)
    s.connect("${socketPath}")
    socket.send_fds(s, [json.dumps(req).encode()], [0, 1, 2])
    reply = s.recv(65536)
    if not reply:
        sys.exit("game-play: the game sandbox service ended without an answer (journalctl -u 'game-sandbox@*')")
    reply = json.loads(reply)
    if "error" in reply:
        sys.exit(f"game-play: {reply['error']}")
    sys.exit(reply["exit"])
  '';

  sandboxed = lib.attrValues cfg.games;
in
{
  options.gameSandbox = {
    desktopUser = mkOption {
      type = types.str;
      description = "The user who may start the games (the only one who can connect to the sandbox service).";
    };
    hide = mkOption {
      type = types.listOf types.str;
      default = [
        "/home"
        "/root"
        "/run/user"
        "/mnt"
        "/media"
        "/srv"
        "/tmp"
        "/var/tmp"
        "/dev/shm"
      ];
      description = "Emptied in every game's view; binds are put back under them.";
    };
    games = mkOption {
      type = types.attrsOf gameType;
      default = { };
    };
  };

  config = lib.mkIf (cfg.games != { }) {
    assertions = lib.concatLists (
      lib.mapAttrsToList (
        n: g:
        map (b: {
          assertion = lib.any (h: lib.hasPrefix "${h}/" b.to) cfg.hide;
          message = "gameSandbox.games.${n}: bind target ${b.to} is not under one of gameSandbox.hide";
        }) g.binds
      ) cfg.games
    );

    users.users = lib.listToAttrs (
      map (
        g:
        lib.nameValuePair g.user {
          isSystemUser = true;
          group = g.user;
          inherit (g) home;
          createHome = true;
          homeMode = "0700";
        }
      ) sandboxed
    );
    users.groups = lib.listToAttrs (map (g: lib.nameValuePair g.user { }) sandboxed);

    environment.systemPackages = [ gamePlay ];

    systemd.sockets.game-sandbox = {
      description = "Start games in their sandboxes (game-play)";
      wantedBy = [ "sockets.target" ];
      socketConfig = {
        ListenSequentialPacket = socketPath;
        Accept = true;
        SocketUser = cfg.desktopUser;
        SocketMode = "0600";
      };
    };
    systemd.services."game-sandbox@" = {
      description = "A game in its sandbox";
      path = [
        pkgs.util-linux
        pkgs.coreutils
      ];
      serviceConfig = {
        ExecStart = "${serve} ${configFile}";
        StandardInput = "socket";
        StandardOutput = "journal";
        StandardError = "journal";
        KillMode = "control-group";
      };
    };

    systemd.tmpfiles.rules = [
      "d ${session} 0755 root root -"
      "d /var/lib/games 0755 root root -"
    ]
    ++ lib.concatMap (
      g:
      map (
        b:
        let
          path = ''"${b.from}"'';
        in
        {
          read = "A+ ${path} - - - - u:${g.user}:rX,d:u:${g.user}:rX";
          write = "A+ ${path} - - - - u:${g.user}:rwX,d:u:${g.user}:rwX";
          own = "Z ${path} - ${g.user} ${g.user} -";
        }
        .${b.access}
      ) g.binds
    ) sandboxed;

    # /dev/udmabuf for every game's user (GPU imports of host memory).
    # Controllers for the games' users with controllers: gamepads' event nodes, and the hidraw nodes of Sony,
    # Nintendo and Valve controllers (SDL's hidapi; Moonshine's virtual DualSense is one). Never a keyboard's or a mouse's.
    services.udev.extraRules =
      let
        # Group entries (each game's user has a group of its own): logind rewrites these devices' user entries (uaccess)
        # whenever the active session changes, and drops any other user's.
        aclOf = gs: lib.concatMapStringsSep "," (g: "g:${g.user}:rw") gs;
        all = aclOf sandboxed;
        pads = aclOf (lib.filter (g: g.controllers) sandboxed);
      in
      ''
        KERNEL=="udmabuf", RUN+="${pkgs.acl}/bin/setfacl -m ${all} $env{DEVNAME}"
      ''
      + lib.optionalString (pads != "") ''
        SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT_JOYSTICK}=="1", RUN+="${pkgs.acl}/bin/setfacl -m ${pads} $env{DEVNAME}"
        SUBSYSTEM=="hidraw", KERNELS=="*:054C:*|*:057E:*|*:28DE:*", RUN+="${pkgs.acl}/bin/setfacl -m ${pads} $env{DEVNAME}"
      '';
  };
}
