{
  nixos.base = {
    config,
    lib,
    pkgs,
    ...
  }: let
    mkFerrisConfig = isWide: let
      baseRows =
        if isWide
        then ''
          esc  grv  1    2    3    4    5    6    7    8    9    0    -    =    bspc
          tab  q    w    e    r    t    [    y    u    i    o    p    '    \
          esc  a    s    d    f    g    ]    h    j    k    l    scln ret
          lsft z    x    c    v    b    /    n    m    ,    .    rsft
          lctl lmet @nav           spc                 @osr rmet @sym
        ''
        else ''
          esc  grv  1    2    3    4    5    6    7    8    9    0    -    =    bspc
          tab  q    w    e    r    t    y    u    i    o    p    [    ]    \
          esc  a    s    d    f    g    h    j    k    l    scln '    ret
          lsft z    x    c    v    b    n    m    ,    .    /    @osr
          lctl lmet @nav           spc                 @sym rmet rctl
        '';

      navRows =
        if isWide
        then ''
          _    _    _    _    _    _    _    _    _    _    _    _    _    _    _
          _    esc  @tbl @swp @tbr @tbn _    home @pd  @pu  end  @cw  _    _
          _    @oa  @oc  @om  @os  @lch _    left down up   rght tab  _
          _    @un  @ct  @cp  @ps  @rdo ssrq ret  bspc del  menu _
          _    _    _              ret                 _    _    @num
        ''
        else ''
          _    _    _    _    _    _    _    _    _    _    _    _    _    _    _
          _    esc  @tbl @swp @tbr @tbn home @pd  @pu  end  @cw  _    _    _
          _    @oa  @oc  @om  @os  @lch left down up   rght tab  _    _
          _    @un  @ct  @cp  @ps  @rdo ret  bspc del  menu ssrq _
          _    _    _              ret                 @num _    _
        '';

      symRows =
        if isWide
        then ''
          _    _    _    _    _    _    _    _    _    _    _    _    _    _    _
          _    @pl  [    @lb  @lp  @lt  _    @gt  @rp  @rb  ]    @tld _    _
          _    -    @st  @und =    @at  _    @hs  @os  @om  @oc  @oa  _
          _    @cr  @cln scln /    @pc  grv  @dl  \    @am  @pip _
          _    _    @num           _                   _    _    _
        ''
        else ''
          _    _    _    _    _    _    _    _    _    _    _    _    _    _    _
          _    @pl  [    @lb  @lp  @lt  @gt  @rp  @rb  ]    @tld _    _    _
          _    -    @st  @und =    @at  @hs  @os  @om  @oc  @oa  _    _
          _    @cr  @cln scln /    @pc  @dl  \    @am  @pip grv  _
          _    _    @num           _                   _    _    _
        '';

      numRows =
        if isWide
        then ''
          _    _    _    _    _    _    _    _    _    _    _    _    _    _    _
          _    XX   =    /    @st  XX   _    XX   7    8    9    XX   _    _
          _    @oa  @oc  @om  @os  @ofn _    .    4    5    6    0    _
          _    XX   @und -    @pl  XX   XX   XX   1    2    3    _
          _    _    _              spc                 _    _    _
        ''
        else ''
          _    _    _    _    _    _    _    _    _    _    _    _    _    _    _
          _    XX   =    /    @st  XX   XX   7    8    9    XX   _    _    _
          _    @oa  @oc  @om  @os  @ofn .    4    5    6    0    _    _
          _    XX   @und -    @pl  XX   XX   1    2    3    XX   _
          _    _    _              spc                 _    _    _
        '';

      fnRows =
        if isWide
        then ''
          _    _    _    _    _    _    _    _    _    _    _    _    _    _    _
          _    _    f10  f11  f12  _    _    _    f7   f8   f9   _    _    _
          _    _    _    _    _    _    _    _    f4   f5   f6   _    _
          _    _    _    _    _    _    _    _    f1   f2   f3   _
          _    _    _              _                   _    _    _
        ''
        else ''
          _    _    _    _    _    _    _    _    _    _    _    _    _    _    _
          _    _    f10  f11  f12  _    _    f7   f8   f9   _    _    _    _
          _    _    _    _    _    _    _    f4   f5   f6   _    _    _
          _    _    _    _    _    _    _    f1   f2   f3   _    _
          _    _    _              _                   _    _    _
        '';

      # Explicit copy of `baseRows` with only `grv` -> `@ggrv` and `esc`/`caps` -> `@gg1`:
      # Kanata defaults `delegate-to-first-layer` to `no`, so `_` in a switched
      # layer falls through to `defsrc` (breaking `@nav`, `@osr`, `@sym`, wide-mod).
      # Bind both `esc` and `caps` because Akko Alice firmware sends `KEY_ESC` on CapsLock.
      gamingRows =
        if isWide
        then ''
          @gg1 @ggrv 1    2    3    4    5    6    7    8    9    0    -    =    bspc
          tab  q     w    e    r    t    [    y    u    i    o    p    '    \
          @gg1 a     s    d    f    g    ]    h    j    k    l    scln ret
          lsft z     x    c    v    b    /    n    m    ,    .    rsft
          lctl lmet  @nav           spc                 @osr rmet @sym
        ''
        else ''
          @gg1 @ggrv 1    2    3    4    5    6    7    8    9    0    -    =    bspc
          tab  q     w    e    r    t    y    u    i    o    p    [    ]    \
          @gg1 a     s    d    f    g    h    j    k    l    scln '    ret
          lsft z     x    c    v    b    n    m    ,    .    /    @osr
          lctl lmet  @nav           spc                 @sym rmet rctl
        '';

      # Left-hand gaming layer (held via CapsLock): pulls hotbar 6-0, right-hand
      # game keys (Y-P, H-L, N-., Enter/Backspace), and holdable lalt onto the
      # left hand so the right hand never leaves the mouse.
      g1Rows = ''
        _    _    6    7    8    9    0    _    _    _    _    _    _    _    _
        _    y    u    i    o    p    _    _    _    _    _    _    _    _
        _    h    j    k    l    _    _    _    _    _    _    _    _
        _    n    m    ,    .    bspc _    _    _    _    _    _
        _    _    lalt           ret                 _    _    _
      '';

      # Explicit copy of `baseRows` for Deadlock (auto-switched on steam_app_1422450):
      # only `grv` -> `@dlgrv`, `6` -> `@dlshp`, `esc`/`caps` -> `@dl1`, `lalt` ->
      # `@dlnav` (tap: Dash `lsft`, hold: `@nav`), and palm `lmet` -> `@dlwin` /
      # `lctl` -> `@dlctl` (1-tap-only macros so they cannot be held down or fire
      # `Mod+*`/`Ctrl+*`; `Mod` stays on `rmet` and `@nav` + `d`) differ.
      # Bind both `esc` and `caps` because Akko Alice firmware sends `KEY_ESC` on CapsLock.
      deadlockRows =
        if isWide
        then ''
          @dl1   @dlgrv 1      @dlpng 3    4    5    @dlshp 7    8    9    0    -    =    bspc
          tab    q      w      e      r    t    [    y      u    i    o    p    '    \
          @dl1   a      s      d      f    g    ]    h      j    k    l    scln ret
          lsft   z      x      c      v    b    /    n      m    ,    .    rsft
          @dlctl @dlwin @dlnav             spc                   @osr rmet @sym
        ''
        else ''
          @dl1   @dlgrv 1      @dlpng 3    4    5    @dlshp 7    8    9    0    -    =    bspc
          tab    q      w      e      r    t    y    u      i    o    p    [    ]    \
          @dl1   a      s      d      f    g    h    j      k    l    scln '    ret
          lsft   z      x      c      v    b    n    m      ,    .    /    @osr
          @dlctl @dlwin @dlnav             spc                   @sym rmet rctl
        '';

      # Deadlock out-of-combat utility layer (held via CapsLock/Esc): Pause,
      # teammate cams 1-5 (F1-F5), Quickbuy (F6), Voice/Mute (F10 on v),
      # Upgrade 1-4 (Alt+F/G/R/T), and Team/All Chat (`@dlcht`).
      dl1Rows = ''
        _    p    f1   f2   f3   f4   f5   f6   _    _    _    _    _    _    _
        _    _    _    _    A-r  A-t  _    _    _    _    _    _    _    _
        _    _    _    _    A-f  A-g  _    _    _    _    _    _    _
        _    _    _    _    f10  _    _    _    _    _    _    _
        _    _    _              @dlcht              _    _    _
      '';

      rightChords =
        if isWide
        then ''
          (u i) '     55 first-release (base nav num fn gaming g1 deadlock dl1)
          (i o) @gte  55 first-release (base nav num fn gaming g1 deadlock dl1)
          (, .) C-bspc 55 first-release (base sym num fn gaming g1 deadlock dl1)
        ''
        else ''
          (y u) '     55 first-release (base nav num fn gaming g1 deadlock dl1)
          (u i) @gte  55 first-release (base nav num fn gaming g1 deadlock dl1)
          (m ,) C-bspc 55 first-release (base sym num fn gaming g1 deadlock dl1)
        '';
    in ''
      (defsrc
        esc  grv  1    2    3    4    5    6    7    8    9    0    -    =    bspc
        tab  q    w    e    r    t    y    u    i    o    p    [    ]    \
        caps a    s    d    f    g    h    j    k    l    scln '    ret
        lsft z    x    c    v    b    n    m    ,    .    /    rsft
        lctl lmet lalt           spc                 ralt rmet rctl
      )

      (defvirtualkeys
        swalt lalt
        capslk nop0
      )

      (defalias
        nav  (multi (layer-while-held nav) (on-release release-vkey swalt))
        sym  (layer-while-held sym)
        num  (layer-while-held num)
        ofn  (one-shot 2000 (layer-while-held fn))

        oa   (one-shot 2000 lalt)
        oc   (one-shot 2000 lctl)
        om   (one-shot 2000 lmet)
        os   (one-shot 2000 lsft)
        osr  (one-shot 2000 rsft)

        tbl  C-S-tab
        swp  (multi (on-press press-vkey swalt) tab)
        tbr  C-tab
        tbn  (fork C-t (unshift lctl w) (lsft rsft))
        lch  M-spc
        pu   (fork pgup (multi (release-key lsft) (release-key rsft) (mwheel-up 50 120)) (lsft rsft))
        pd   (fork pgdn (multi (release-key lsft) (release-key rsft) (mwheel-down 50 120)) (lsft rsft))
        cw   (switch
               ((input virtual capslk)) (multi caps (on-press release-vkey capslk)) break
               (lsft rsft) (multi (unshift caps) (on-press press-vkey capslk)) break
               () (caps-word-toggle 65535) break)

        un   C-z
        ct   C-x
        cp   C-c
        ps   C-v
        rdo  C-y

        ex   S-1
        at   S-2
        hs   S-3
        dl   S-4
        pc   S-5
        cr   S-6
        am   S-7
        st   S-8
        lp   S-9
        rp   S-0
        pl   S-=
        lb   S-[
        rb   S-]
        lt   S-,
        gt   S-.
        cln  S-scln
        tld  S-grv
        und  S--
        pip  S-\

        neq  (macro S-1 =)
        lte  (macro S-, =)
        gte  (macro S-. =)
        arw  (macro = S-.)
        dotb (macro . S-[)

        we   (switch ((layer nav)) C-min break () @neq break)
        er   (switch ((layer nav)) C-eql break () @lte break)
        rt   (switch ((layer nav)) C-S-t break () grv break)

        ;; Gaming layer aliases: tap CapsLock for Esc or hold for g1;
        ;; tap-dance grave for console / F12 overlay / screenshot.
        gg1   (tap-hold-press 180 180 esc (layer-while-held g1))
        ggrv  (tap-dance 200 (grv f12 ssrq))

        ;; Deadlock layer aliases: tap CapsLock for Esc or hold for dl1;
        ;; grave = Extra Info / hold Pause; 2 = Quick Ping 1-3 (F7-F9);
        ;; 6 = Shop / hold Quickbuy (F6) / 2x Shop+Search; dl1+Space = Team/All Chat;
        ;; lalt = tap Dash (lsft) / hold @nav (tap-hold-release avoids WASD overlap);
        ;; palm lmet/lctl = 1-tap macros so they cannot be held down for chords.
        dl1   (tap-hold-press 180 180 esc (layer-while-held dl1))
        dlgrv (tap-hold-press 180 180 grv p)
        dlpng (tap-dance 200 (f7 f8 f9))
        dlshp (tap-dance 200 ((tap-hold-press 180 180 6 f6) (macro 6 30 bspc)))
        dlcht (tap-hold-press 180 180 ret S-ret)
        dlnav (tap-hold-release 150 150 lsft @nav)
        dlwin (macro lmet)
        dlctl (macro lctl)
      )

      (defchordsv2
        (w e)   @we   55 first-release (base num fn gaming g1 deadlock dl1)
        (e r)   @er   55 first-release (base num fn gaming g1 deadlock dl1)
        (r t)   @rt   55 first-release (base num fn gaming g1 deadlock dl1)
        (w e r) C-0   55 first-release (base sym num fn gaming g1 deadlock dl1)
        (s d)   @arw  55 first-release (base nav num fn gaming g1 deadlock dl1)
        (d f)   @dotb 55 first-release (base nav num fn gaming g1 deadlock dl1)
        ${rightChords}
      )

      (deflayer base
        ${baseRows}
      )

      (deflayer nav
        ${navRows}
      )

      (deflayer sym
        ${symRows}
      )

      (deflayer num
        ${numRows}
      )

      (deflayer fn
        ${fnRows}
      )

      (deflayer gaming
        ${gamingRows}
      )

      (deflayer g1
        ${g1Rows}
      )

      (deflayer deadlock
        ${deadlockRows}
      )

      (deflayer dl1
        ${dl1Rows}
      )
    '';
    sharedDefCfg = ''
      process-unmapped-keys yes
      concurrent-tap-hold yes
      movemouse-inherit-accel-state yes
      movemouse-smooth-diagonals yes
      linux-device-detect-mode keyboard-only
    '';

    aliceConfigFile = pkgs.writeTextFile {
      name = "kanata-alice-config.kdb";
      text = ''
        (defcfg
          ${sharedDefCfg}
          linux-output-device-name kanata-alice
          linux-dev-names-include (
            "Akko Keyboard"
          )
          linux-continue-if-no-devs-found yes)

        ${mkFerrisConfig false}
      '';
      checkPhase = ''
        ${lib.getExe config.services.kanata.package} --cfg "$target" --check --debug
      '';
    };
  in {
    hardware.uinput.enable = true;

    services.kanata = {
      enable = true;
      keyboards = {
        ansi = {
          devices = [];
          # Localhost-only TCP IPC for `umbriel-gaming-submap` (ansi=5829, alice=5830).
          port = 5829;
          extraDefCfg = ''
            ${sharedDefCfg}
            linux-output-device-name kanata-ansi
            linux-dev-names-exclude (
              "Corne"
              "Akko Keyboard"
              "Endgame Gear Endgame Gear OP1 8k v2 Gaming Mouse Keyboard"
              "kanata-alice"
              "kanata-ansi"
            )
          '';
          config = mkFerrisConfig true;
        };
      };
    };

    # Sibling unit for the Akko Alice rather than a second `services.kanata.keyboards`
    # entry: nixpkgs warns whenever >1 keyboard sets `devices = []`, even though
    # `linux-dev-names-include`/`exclude` already prevent any device race condition.
    systemd.services.kanata-alice = {
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        Type = "notify";
        ExecStart = ''
          ${lib.getExe config.services.kanata.package} \
            --cfg ${aliceConfigFile} \
            --symlink-path ''${RUNTIME_DIRECTORY}/alice \
            --port 5830
        '';
        DynamicUser = true;
        RuntimeDirectory = "kanata-alice";
        SupplementaryGroups = with config.users.groups; [
          input.name
          uinput.name
        ];

        DeviceAllow = [
          "/dev/uinput rw"
          "char-input r"
        ];
        CapabilityBoundingSet = [""];
        DevicePolicy = "closed";
        IPAddressAllow = ["localhost"];
        IPAddressDeny = ["any"];
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        PrivateNetwork = false;
        PrivateUsers = true;
        ProcSubset = "pid";
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        RestrictAddressFamilies = ["AF_UNIX" "AF_INET"];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        SystemCallArchitectures = ["native"];
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
          "~@resources"
        ];
        UMask = "0077";
      };
    };
  };
}
