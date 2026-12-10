# DNS always goes to the LAN resolvers: directly at home, through the tailnet
# subnet routes elsewhere. The uplink's own DNS is ignored unless `netmode dns
# local` is used. The exit node is opt-in (`netmode exit on`) and is switched off
# whenever the laptop is at home. On a "direct" network (a router that already
# tunnels everything itself, e.g. a WireGuard travel router) tailscaled is
# stopped and the router's DNS is used instead. See `netmode help`.
{
  config,
  lib,
  pkgs,
  host,
  ...
}:

let
  # "Home" is a known Wi-Fi SSID or default-gateway MAC, one per line in
  # secrets/netmode.enc.yaml (keys: ssids, gateways). "Direct" networks are
  # listed by SSID under direct_ssids.
  homeSecret = key: {
    sopsFile = host.secretsFile "netmode";
    inherit key;
    group = "wheel";
    mode = "0440";
  };
  tunnelRoute = "192.168.74.0/24";
  # Tried in order by `netmode exit on`; the first online one wins
  exitNodes = [
    "nuc-router-mpc00"
    "nuc-router-mpc01"
  ];
  resolvers = [
    "192.168.74.52"
    "192.168.74.53"
    "192.168.74.54"
  ];

  netmode = pkgs.writeShellApplication {
    name = "netmode";
    runtimeInputs = [
      config.services.tailscale.package
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.iproute2
      pkgs.iputils
      pkgs.jq
      pkgs.networkmanager
      pkgs.systemd
      pkgs.util-linux
    ];
    text = ''
      ROUTE="${tunnelRoute}"
      METRIC=10000
      STATE=/run/netmode/local
      SSIDS="${config.sops.secrets.netmode-home-ssids.path}"
      GATEWAYS="${config.sops.secrets.netmode-home-gateways.path}"
      DIRECT_SSIDS="${config.sops.secrets.netmode-direct-ssids.path}"
      # Present while tailscaled is stopped by `apply` on a direct network
      AUTO_DOWN=/run/netmode/auto-down
      HOME_VIA=""
      EXIT_NODES=(${lib.escapeShellArgs exitNodes})

      usage() {
        cat <<'EOF'
      Usage: netmode <command>

        status              Location, tunnel, DNS mode, guard, and a lookup test
        dns local           Use this network's DNS servers (captive portal, or the
                            tunnel won't come up). Undone on the next network change
        dns secure          Back to the LAN resolvers
        tunnel up|down      Start/stop tailscaled (down lasts until up or reboot)
        guard on|off        Blackhole the tunnel route when the tunnel is down, so
                            DNS can't leak to the local network. Automatic: on away
                            from home, off at home and on direct networks;
                            re-applied on network change
        exit [status]       Show the exit node in use, and which ones are available
        exit on [node]      Send all traffic through an exit node: the one named, or
                            the first online of the home routers. Local-network
                            access stays direct. Switched off on arriving home
        exit off            Send internet traffic straight out the local network
        apply               Re-apply the automatic policy (run by NetworkManager)

      On a direct network (its router already tunnels all traffic), apply stops
      tailscaled, turns the guard off and uses the network's DNS; it starts
      tailscaled again on the next network that is not direct.
      EOF
      }

      log() { logger -t netmode "$*"; echo "$*"; }

      as_root() {
        if [ "$(id -u)" -ne 0 ]; then exec sudo "$0" "$@"; fi
      }

      active_ssids() {
        local uuid
        nmcli -t -f UUID,TYPE connection show --active 2>/dev/null \
          | awk -F: '$2 == "802-11-wireless" {print $1}' \
          | while read -r uuid; do
            nmcli -g 802-11-wireless.ssid connection show "$uuid" 2>/dev/null | sed 's/\\:/:/g'
          done
      }

      gateway_macs() {
        local gw dev
        ip -4 -o route show default \
          | awk '{for (i = 1; i < NF; i++) {if ($i == "via") g = $(i + 1); if ($i == "dev") d = $(i + 1)} print g, d}' \
          | while read -r gw dev; do
            # Make sure the neighbour entry exists right after link-up
            ping -c1 -W1 -I "$dev" "$gw" >/dev/null 2>&1 || true
            ip neigh show "$gw" dev "$dev" \
              | awk '{for (i = 1; i < NF; i++) if ($i == "lladdr") print tolower($(i + 1))}'
          done
      }

      matches() { [ -r "$2" ] && [ -n "$1" ] && grep -Fxqi -- "$1" "$2"; }

      at_home() {
        local v
        while read -r v; do
          if matches "$v" "$SSIDS"; then HOME_VIA=wifi; return 0; fi
        done < <(active_ssids)
        while read -r v; do
          if matches "$v" "$GATEWAYS"; then HOME_VIA=gateway; return 0; fi
        done < <(gateway_macs)
        return 1
      }

      on_direct() {
        local v
        while read -r v; do
          if matches "$v" "$DIRECT_SSIDS"; then return 0; fi
        done < <(active_ssids)
        return 1
      }

      uplinks() {
        ip -o route show default | awk '{for (i = 1; i < NF; i++) if ($i == "dev") print $(i + 1)}' \
          | grep -v '^tailscale' | sort -u
      }

      con_uuid() { nmcli -g GENERAL.CON-UUID device show "$1" 2>/dev/null || true; }

      uplink_dns() {
        nmcli -g IP4.DNS,IP6.DNS device show "$1" 2>/dev/null \
          | tr '|' '\n' | sed -e 's/[[:space:]]//g' -e 's/\\//g' | grep -v -e '^$' -e '^fe80' || true
      }

      ts_json() { tailscale status --json 2>/dev/null; }

      # Short MagicDNS name of a peer, the form --exit-node accepts
      peer_name='(.DNSName | split(".")[0])'

      # "<name> <online>" of the exit node in use; empty when there is none
      exit_current() {
        ts_json | jq -r "
          ([.Peer[]? | select(.ExitNode) | \"\($peer_name) \(.Online)\"] | first)
          // (.ExitNodeStatus | if . then \"\(.ID) \(.Online)\" else empty end)"
      }

      exit_options() {
        ts_json | jq -r "[.Peer[]? | select(.ExitNodeOption)
          | \"\($peer_name)\" + (if .Online then \"\" else \" (offline)\" end)]
          | if length > 0 then join(\", \") else \"none\" end"
      }

      exit_desc() {
        local cur name online
        cur=$(exit_current)
        if [ -z "$cur" ]; then echo off; return; fi
        read -r name online <<<"$cur"
        if [ "$online" = true ]; then echo "on via $name"; else echo "on via $name (OFFLINE: no internet)"; fi
      }

      exit_on() {
        local json node
        json=$(ts_json) || { echo "tailscaled is not running (netmode tunnel up)" >&2; exit 1; }
        for node in "$@"; do
          if jq -e --arg n "$node" \
            "any(.Peer[]?; $peer_name == \$n and .ExitNodeOption and .Online)" \
            <<<"$json" >/dev/null; then
            tailscale set --exit-node="$node" --exit-node-allow-lan-access
            log "exit node on via $node"
            if at_home; then echo "note: at home; the next network change switches it off" >&2; fi
            return
          fi
        done
        echo "none of these is an online exit node: $*" >&2
        echo "available: $(exit_options)" >&2
        exit 1
      }

      exit_off() {
        tailscale set --exit-node=
        log "exit node off"
      }

      exit_status() {
        printf '%-10s %s\n' exit "$(exit_desc)"
        printf '%-10s %s\n' available "$(exit_options)"
      }

      guard_is_on() { [ -n "$(ip route show exact "$ROUTE" type blackhole)" ]; }
      guard_on() { ip route replace blackhole "$ROUTE" metric "$METRIC"; }
      guard_off() { ip route del blackhole "$ROUTE" metric "$METRIC" 2>/dev/null || true; }

      dns_local() {
        mkdir -p "$(dirname "$STATE")"
        : >"$STATE"
        local dev
        for dev in $(uplinks); do
          mapfile -t servers < <(uplink_dns "$dev")
          if [ "''${#servers[@]}" -eq 0 ]; then
            echo "$dev: network provided no DNS servers, skipping" >&2
            continue
          fi
          resolvectl dns "$dev" "''${servers[@]}"
          resolvectl domain "$dev" '~.'
          resolvectl default-route "$dev" yes
          echo "$dev $(con_uuid "$dev")" >>"$STATE"
          log "dns local on $dev: ''${servers[*]}"
        done
        [ -s "$STATE" ] || { rm -f "$STATE"; echo "no uplink with DNS servers found" >&2; return 1; }
      }

      dns_secure() {
        local dev
        for dev in $( { [ -f "$STATE" ] && awk '{print $1}' "$STATE"; uplinks; } | sort -u); do
          resolvectl revert "$dev" 2>/dev/null || true
        done
        rm -f "$STATE"
        log "dns secure"
      }

      # Drop local DNS for any device whose connection has changed since
      # `dns local`, so it never carries over to another network.
      expire_local() {
        [ -f "$STATE" ] || return 0
        local dev uuid keep=""
        while read -r dev uuid; do
          if [ -n "$uuid" ] && [ "$(con_uuid "$dev")" = "$uuid" ]; then
            keep+="$dev $uuid"$'\n'
          else
            resolvectl revert "$dev" 2>/dev/null || true
            log "dns local expired on $dev"
          fi
        done <"$STATE"
        if [ -n "$keep" ]; then printf '%s' "$keep" >"$STATE"; else rm -f "$STATE"; fi
      }

      # tailscaled is started/stopped without waiting: apply also runs as a
      # unit ordered after tailscaled, and starting it re-runs apply.
      tunnel_resume() {
        [ -f "$AUTO_DOWN" ] || return 0
        rm -f "$AUTO_DOWN"
        systemctl start --no-block tailscaled
        log "apply: tunnel up (left direct network)"
      }

      apply() {
        if on_direct; then
          if systemctl is-active -q tailscaled; then
            mkdir -p "$(dirname "$AUTO_DOWN")"
            : >"$AUTO_DOWN"
            systemctl stop --no-block tailscaled
          fi
          guard_off
          expire_local
          dns_local || true
          log "apply: direct (tunnel down, guard off, dns local)"
          return
        fi
        tunnel_resume
        if at_home; then
          tailscale set --accept-routes=false 2>/dev/null || true
          tailscale set --exit-node= 2>/dev/null || true
          guard_off
          log "apply: home (routes off, exit node off, guard off)"
        else
          tailscale set --accept-routes=true 2>/dev/null || true
          guard_on
          log "apply: away (routes on, guard on)"
        fi
        expire_local
      }

      status() {
        local location tunnel router routes exit dns
        if at_home; then
          location="home (matched $HOME_VIA)"
        elif on_direct; then
          location="direct (router tunnels; tailscaled stopped by apply)"
        else
          location=away
        fi
        [ -r "$SSIDS" ] || location+=" [home list unreadable]"
        if systemctl is-active -q tailscaled; then
          tunnel=$(tailscale status --json 2>/dev/null | jq -r '.BackendState' || echo unknown)
          router=$(tailscale status --json 2>/dev/null \
            | jq -r --arg r "$ROUTE" '[.Peer[]? | select((.PrimaryRoutes // []) | index($r)) | .Online] | if any then "online" else "offline" end' \
            || echo unknown)
          routes=$(tailscale debug prefs 2>/dev/null | jq -r 'if .RouteAll then "on" else "off" end' || echo unknown)
          exit=$(exit_desc)
        else
          tunnel=stopped router=- routes=- exit=-
        fi
        if [ -f "$STATE" ]; then
          dns="local ($(awk '{print $1}' "$STATE" | paste -sd, -))"
        else
          dns="secure (${lib.concatStringsSep ", " resolvers})"
        fi

        printf '%-10s %s\n' location "$location"
        printf '%-10s %s (subnet router %s, accept-routes %s)\n' tunnel "$tunnel" "$router" "$routes"
        printf '%-10s %s\n' exit "$exit"
        printf '%-10s %s\n' dns "$dns"
        printf '%-10s %s\n' guard "$(guard_is_on && echo on || echo off)"
        if timeout 4 resolvectl query --cache=no -t A example.com >/dev/null 2>&1; then
          printf '%-10s %s\n' lookup ok
        else
          printf '%-10s %s\n' lookup FAILED
        fi
      }

      case "''${1:-status}" in
        status) status ;;
        apply) as_root "$@"; apply ;;
        dns)
          case "''${2:-}" in
            local) as_root "$@"; dns_local || exit 1 ;;
            secure) as_root "$@"; dns_secure ;;
            *) usage; exit 1 ;;
          esac
          ;;
        tunnel)
          case "''${2:-}" in
            up) as_root "$@"; rm -f "$AUTO_DOWN"; systemctl start tailscaled; log "tunnel up" ;;
            down) as_root "$@"; rm -f "$AUTO_DOWN"; systemctl stop tailscaled; log "tunnel down" ;;
            *) usage; exit 1 ;;
          esac
          ;;
        guard)
          case "''${2:-}" in
            on) as_root "$@"; guard_on; log "guard on" ;;
            off) as_root "$@"; guard_off; log "guard off" ;;
            *) usage; exit 1 ;;
          esac
          ;;
        exit)
          case "''${2:-status}" in
            status) exit_status ;;
            on) if [ $# -ge 3 ]; then exit_on "$3"; else exit_on "''${EXIT_NODES[@]}"; fi ;;
            off) exit_off ;;
            *) usage; exit 1 ;;
          esac
          ;;
        help | -h | --help) usage ;;
        *) usage; exit 1 ;;
      esac
    '';
  };

  dispatcher = pkgs.writeShellScript "netmode-dispatcher" ''
    case "$2" in
      up | down | dhcp4-change | dhcp6-change)
        ${pkgs.systemd}/bin/systemctl restart --no-block netmode-apply.service
        ;;
    esac
  '';
in
{
  # The uplink's DNS servers are never used unless `netmode dns local`
  networking.networkmanager.dns = lib.mkForce "none";
  services.resolved.settings.Resolve = {
    DNS = resolvers;
    Domains = [ "~." ];
  };

  sops.secrets.netmode-home-ssids = homeSecret "ssids";
  sops.secrets.netmode-home-gateways = homeSecret "gateways";
  sops.secrets.netmode-direct-ssids = homeSecret "direct_ssids";

  networking.networkmanager.dispatcherScripts = [
    {
      type = "basic";
      source = dispatcher;
    }
  ];

  # Also runs whenever tailscaled starts, so routes are set once it is up
  systemd.services.netmode-apply = {
    after = [ "tailscaled.service" ];
    wantedBy = [ "tailscaled.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${netmode}/bin/netmode apply";
    };
  };

  environment.systemPackages = [ netmode ];
}
