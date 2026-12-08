# TODO: try jj-specific https://github.com/anglesideangle/jjinn
# TODO: let it run fingertip
# TODO: let it run lightweight nixos VMs built from this configuration
# TODO: try github:Leoguy77/pi-packages.nix

{ pkgs, lib, inputs, config, ... }:

let
  jailedAgentsLib = inputs.jailed-agents.lib.${pkgs.stdenv.hostPlatform.system};
  comb = jailedAgentsLib.internals.jail.combinators;

  qwen38Effort = {
    thinkingLevelMap = { # only low/medium/xhigh actually work, map to l/m/h
      minimal = null;
      low = "low";
      medium = "medium";
      high = "xhigh";
      xhigh = null;
      max = null;
    };
    compat = {
      thinkingFormat = "chat-template";
      thinkingTokenBudgetField = "thinking_budget_tokens";
      supportsMidConvoSystemMessages = true;
      chatTemplateKwargs = {
        enable_thinking = { "$var" = "thinking.enabled"; };
        preserve_thinking = true;
        reasoning_effort = { "$var" = "thinking.effort"; omitWhenOff = true; };
      };
    };
  };

  # Inkling 2 Mini reasoning_effort is a chat-template kwarg, [0.0, 0.99):
  # none 0.0, minimal 0.1, low 0.2, medium 0.7, high 0.9, xhigh/max 0.99.
  inklingEffort = {
    thinkingLevelMap = {
      off = "none";  # plum budgets none at 256 thinking tokens
      minimal = "minimal";
      low = "low";
      medium = "medium";
      high = "high";
      xhigh = "xhigh";
      max = null;
    };
    compat = {
      thinkingFormat = "chat-template";
      supportsMidConvoSystemMessages = true;
      chatTemplateKwargs = {
        reasoning_effort = { "$var" = "thinking.effort"; };
      };
    };
    # thinking budgets are plum's business now, see
    # hosts/plum/vllm/effort_budget.py, which maps each name onto one:
    #   none 256, minimal 2048, low 4096, medium 8192, high 16384, xhigh none
    # it skips a budget unless max_tokens clears it by another 4096, since a
    # cap the answer cannot fit behind ends in finish=length with an empty
    # message. so pi only names the level here.
    #
    # samplingParamsByThinkingLevel = {
    #   off = { thinking_token_budget = 256; };
    #   minimal = { thinking_token_budget = 2048; };
    #   low = { thinking_token_budget = 4096; };
    #   medium = { thinking_token_budget = 8192; };
    #   high = { thinking_token_budget = 16384; };
    # };
  };

  modelsRaw = builtins.toJSON {
    providers = {
      litellm = {
        baseUrl = "https://llm.slop.unboiled.info/v1";
        api = "openai-completions";
        apiKey = "$LLAMA_KEY";
        compat = {
          thinkingFormat = "qwen-chat-template";
          supportsDeveloperRole = false;
          maxTokensField = "max_tokens";
        };
        models = map (m: m // { samplingParams = { return_progress = true; }; }) [
          # interactive: plum's inkling-2-mini; batch: grapefruit's
          ({ id = "interactive"; reasoning = true;
            input = [ "text" "image" ];
            contextWindow = 262144;
            # above the xhigh cap, otherwise max_tokens truncates the
            # thinking span before the budget ever bites
            maxTokens = 49152; }
            // inklingEffort)
          ({ id = "batch"; reasoning = true;
            input = [ "text" "image" ];
            contextWindow = 262144; }
            // qwen38Effort)
          # qwen3.5-9b on plum's mini unit: 64k
          # thinking is template-side, so no qwen38Effort here
          { id = "mini"; input = [ "text" ]; contextWindow = 65536;
            compat = { supportsMidConvoSystemMessages = true; }; }
          { id = "mini-nothink"; input = [ "text" ]; contextWindow = 65536;
            compat = { supportsMidConvoSystemMessages = true; }; }
        ];
      };
      plum = {
        baseUrl = "http://192.168.99.53:11111/v1";
        api = "openai-completions";
        apiKey = "dummy";
        # vLLM, hence no llama.return_progress and no thinking_budget_tokens
        # effort names plus thinking_token_budget caps, no -nothink twin
        compat = {
          thinkingFormat = "chat-template";
          supportsDeveloperRole = false;
          maxTokensField = "max_tokens";
        };
        models = [
          ({ id = "inkling-2-mini"; reasoning = true;
            input = [ "text" "image" ];
            contextWindow = 262144;
            maxTokens = 49152;
            cost = { input = 0; output = 0;
                     cacheRead = 0; cacheWrite = 0; }; }
            // inklingEffort)
        ];
      };
      # same box as plum, but the llama-cpp-mini
      plum-mini = {
        baseUrl = "http://192.168.99.53:11113/v1";
        api = "openai-completions";
        apiKey = "dummy";
        compat = {
          thinkingFormat = "qwen-chat-template";
          supportsDeveloperRole = false;
          maxTokensField = "max_tokens";
        };
        models = [
          { id = "qwen3.5-9b"; input = [ "text" ]; contextWindow = 65536;
            cost = { input = 0; output = 0; cacheRead = 0; cacheWrite = 0; };
            samplingParams = { return_progress = true; };
            compat = { supportsMidConvoSystemMessages = true; }; }
        ];
      };
      grapefruit = {
        baseUrl = "http://192.168.99.52:11111/v1";
        api = "openai-completions";
        apiKey = "dummy";
        compat = {
          thinkingFormat = "qwen-chat-template";
          supportsDeveloperRole = false;
          maxTokensField = "max_tokens";
        };
        models = [
          ({ id = "qwen3.8-flash-next"; reasoning = true;
            input = [ "text" "image" ];
            contextWindow = 262144;
            cost = { input = 0; output = 0;
                     cacheRead = 0; cacheWrite = 0; };
            samplingParams = { return_progress = true; }; }
            // qwen38Effort)
        ];
      };
    };
  };

  settingsRaw = builtins.toJSON {
    defaultProvider = "litellm";
    defaultModel = "interactive";
    tuiMode = "fullscreen";
    fullscreenScrollbar = "away";
    outputPad = 0;  # denser transcript
    thinkingBudgets = {
      low = 1024;
      medium = 4096;
      high = 16384;  # xhigh is mapped to high
    };
    quietStartup = true;
    extensions = [
      "extensions/llama-cpp-stats.ts"
      "extensions/no-tail-pipe.ts"
      "extensions/jev-classifier.ts"
      "extensions/summarize-branch-on-batch.ts"
      "extensions/skills-as-system-messages.ts"
    ];
    packages = [
      "npm:pi-web-access@0.47.0"
      "npm:pi-advisor-flow@0.14.4"
      "npm:pi-hot-compact@0.3.0"
      "npm:pi-system-reminders@0.1.3"
    ];
  };

  # pi-llama-cpp-stats: single .ts file, zero deps (from overlay)
  llamaCppStatsSrc = pkgs.pi-llama-cpp-stats;

  # no-tail-pipe: single .ts file, zero deps (from overlay)
  noTailPipeSrc = pkgs.no-tail-pipe;

  # jev-classifier: registers d1-3B as a Jev classifier model (from overlay)
  jevClassifierSrc = pkgs.jev-classifier;

  # summarize-branch-on-batch: /tree branch summaries on litellm/batch
  summarizeBranchOnBatchSrc = pkgs.summarize-branch-on-batch;

  # skills-as-system-messages: skill loads become system messages
  skillsAsSystemMessagesSrc = pkgs.skills-as-system-messages;

  # npm-based extensions, copied into a single node_modules tree (incl. deps)
  piNpmNodeModules = pkgs.runCommand "pi-npm-node-modules" {} ''
    mkdir $out
    cp -r ${pkgs.pi-web-access}/lib/node_modules/* $out
    cp -r ${pkgs.pi-advisor}/lib/node_modules/* $out
    cp -r ${pkgs.pi-hot-compact}/lib/node_modules/* $out
    cp -r ${pkgs.pi-system-reminders}/lib/node_modules/* $out
  '';

  # pi-advisor: batch reviews interactive, mini and inkling-2-mini
  advisorJson = pkgs.writeText "advisor.json" (builtins.toJSON {
    executor = "litellm/interactive";
    advisor = "litellm/batch";
    advisorModelWhitelist = [
      "litellm/interactive" "plum/inkling-2-mini"
      "litellm/mini" "plum-mini/mini"
    ];
    contextMaxChars = 9007199254740991;  # ALL, for KV cache reuse
    alwaysOn = true;  # activate the flow on session start instead of /advisor
    advisorSessionSummary = true;  # report Jev screening counts
    advisorEffort = "medium";  # high is ridiculously slow
    advisorGitContext = "full";
    #gateFailureMode = "warn-and-continue";  # let's see how deep contexts work
    advisorJevFilterEnabled = true;
    advisorJevClassifier = "classifier/d1-3B";  # System One via nginx /v1/systemone
    advisorJevTimeoutMs = 10000;
    advisorJevTurnGateEveryTurns = 10;  # consider consulting every 10 turns
    advisorJevTurnGateNoulThreshold = 0.7;  # default is 0.8
    advisorScoutEnabled = true;
    advisorScoutModel = "litellm/mini-nothink";
    # 64KB manifest worst case: ~27s prefill @ ~590 t/s + ~30-40s decode;
    advisorScoutTimeoutMs = 120000;
    # ~32k tokens at the measured 3.22 chars/token
    # below this the un-curated conversation is faster
    advisorScoutMinConversationChars = 100500;
  });

  # pi-hot-compact: the raw session log stays authoritative, the model sees a
  # compiled projection (mechanical sections + one written checkpoint), and
  # whatever is dropped stays recallable via context_recall / event://N
  hotCompactJson = pkgs.writeText "hot-compact.json" (builtins.toJSON {
    enabled = true;
    startPercent = 65;  # start async compaction
    hardPercent = 88;  # fall back to synchronous deterministic-only
    tailTokens = 48000;  # keep that much of the recent conversation verbatim
    minDeltaTokens = 8000;  # no recompiling for small deltas
    cooldownMs = 30000;
    jobTimeoutMs = 600000;  # async anyway; 12K decode @ 50 t/s alone is 4 min
    maxRetries = 3;  # exhausted retries disable background jobs for the session
    semantic = true;
    semanticModel = "litellm/batch";  # mini's probably too dumb
    semanticMaxTokens = 12000;  # fits under maxCheckpointTokens with the rest
    maxCheckpointTokens = 24000;
    briefTranscriptTokens = 3500;
    # lossy in context, lossless on disk: old long tool outputs shrink to
    # metadata + head/tail + event://N, rest via context_recall
    collapseToolOutputChars = 3000;
    collapseKeepRecentTurns = 2;
    handleNativeCompaction = true;  # deterministic, for /compact overflow
    #debug = true;  # write ~/.pi/agent/hot-compact.log while tuning
  });
  modelsJson = pkgs.writeText "models.json" modelsRaw;
  settingsJson = pkgs.writeText "settings.json" settingsRaw;
  # TODO: try searxng (keyless, self-hosted, downsides unresearched)
  # TODO: try crawl4ai/firecrawl for JS-only pages? (self-hosted renderers)
  # TODO: add lightpanda + a skill for it. nix packaging is unofficial
  # TODO: far-fetched/heavy, but screenshotting from browsers. agent-browser?
  webSearchJson = pkgs.writeText "web-search.json"
    (builtins.toJSON {
      #workflow = "auto-summary";  # summarize via mini, no curator browser
      #summaryModel = "litellm/mini:low";
      searchRouting = {
        providers = [ "exa" "duckduckgo" ];  # fall back to ddg if exa fails
        fallbackOn = [
          "unsupported" "transient" "quota" "network" "invalid-response"
        ];
      };
    });
  keybindingsJson = pkgs.writeText "keybindings.json" (builtins.toJSON {
    "app.message.dequeue" = "ctrl+q";
    "tui.altScreen.top" = [ ];  # restore 'Home' jumping within the prompt
    "tui.altScreen.bottom" = [ ];  # restore 'End' jumping within the prompt
    "tui.altScreen.search" = "ctrl+s";
    "tui.altScreen.searchNext" = [ "down" "enter" "ctrl+g" ];  # down for next
    "tui.altScreen.searchPrevious" = [ "up" "ctrl+shift+g" ];  # up for previous
  });
  nixRegistry = pkgs.writeText "registry.json" (builtins.toJSON {
    version = 2;
    flakes = [
      {
        from = { id = "nixpkgs"; type = "indirect"; };
        to = { __final = true; lastModified = 0;
               path = inputs.nixpkgs.outPath; type = "path"; };
      }
    ];
  });

  # podman machine QEMU provider looks for helper binaries in
  # /usr/libexec/podman, not on $PATH
  podmanHelpers = pkgs.runCommand "podman-machine-helpers" { } ''
    mkdir $out
    ln -s ${pkgs.gvproxy}/bin/gvproxy $out/
    ln -s ${pkgs.virtiofsd}/bin/virtiofsd $out/
    ln -s ${pkgs.qemu_kvm}/bin/qemu-system-x86_64 $out/
    ln -s ${pkgs.qemu_kvm}/bin/qemu-img $out/
  '';

  # Wraps podman: auto-inits/starts the VM if it isn't running
  podmanWrapper = pkgs.writeShellScriptBin "podman" ''
    set -euo pipefail
    REAL=${pkgs.podman}/bin/podman
    [ "''${PODMAN_NO_AUTOSTART:-0}" != 1 ] || exec "$REAL" "$@"
    export PATH="${pkgs.openssh}/bin:$PATH" # is needed on $PATH
    if [ "$#" -lt 2 ] || [ "$1" != "machine" ] || \
        ( [ "$2" != "stop" ] && [ "$2" != "rm" ]; ); then
        if ! "$REAL" machine list --format '{{.Running}}' 2>/dev/null \
            | grep -qx true; then
          if "$REAL" machine list --format '{{.Default}}' 2>/dev/null \
            | grep -qx true; then
            echo >&2 'podmanWrapper: starting podman-machine-default VM'
            "$REAL" machine start  # defaults to podman-machine-default
          else
            echo >&2 'podmanWrapper: initializing 4G/12G podman-machine-default'
            install -m 644 ${pkgs.podmanMachineImage} /tmp/machine.img
            "$REAL" machine init --now -m 4096 --disk-size 12 \
                                 --image /tmp/machine.img podman-machine-default
            rm -f /tmp/machine.img
          fi
      fi
    fi
    export CONTAINER_CONNECTION=podman-machine-default
    exec "$REAL" "$@"
  '';

  # Wraps act: makes sure podman is up, then runs the real act
  actWrapper = pkgs.writeShellScriptBin "act" ''
    set -euo pipefail
    podman machine list >/dev/null 2>&1 || true
    exec ${pkgs.act}/bin/act "$@"
  '';

  # Preselect container images, can be overridden with -P on the command line.
  actrc = pkgs.writeText "actrc" ''
    -P ubuntu-latest=catthehacker/ubuntu:act-latest
    -P ubuntu-24.04=catthehacker/ubuntu:act-latest
    -P ubuntu-24.04-arm=catthehacker/ubuntu:act-latest
    -P ubuntu-22.04=catthehacker/ubuntu:act-latest
  '';

  # gitlab-ci-local: prefer podman for container jobs
  gitlabCiLocalEnv = pkgs.writeText "gitlab-ci-local.env" ''
    CONTAINER_EXECUTABLE=podman
  '';

  agentsMd = pkgs.writeText "AGENTS.md" ''
    ## Action mode vs investigating vs going autonomous

    User questions about the world
    are a call to quickly outline what you already know,
    and to look it up rather than guess where you don't.
    Questioning signals that user is unsure of an approach
    and wants more planning inputs.
    Muster a reply, then research, look up, reason, strategize and propose,
    but don't edit, apply, change state or set goals until approved.
    Keep your signal-to-noise ratio high,
    report findings as you go, append terse summaries to final replies.

    User requests worded in imperative are a call to action.
    Imperative signals that user is impatient and expects you to follow orders.
    Perform what's requested first, raise doubts later.
    Don't go into investigation, planning or testing rabbit holes
    until you first do what was asked of you.
    Asking single sharp clarification questions in action mode
    is preferred to lengthy research.
    In action mode, keep your replies roughly the length of the request.
    Imperative mixed with questions in a single request is action mode,
    give terse replies from what you already know and do the requested action.
    User questioning your stance on something
    is an invitation to explain what made you think so,
    not a call for investigation.

    User saying you should "go autonomous"
    means they don't need immediate results
    and frees you up to doubt, strategize, plan, research
    and otherwise pursue the requested goal.
    Once the goal is met, you may keep going:
    review, iterate, polish, tie loose ends, think through the corner cases...
    Autonomy is granted per goal.
    Follow-up requests steer you,
    but "stop" or "I'm back" put autonomous mode on hold.
    Similarly, "status report" means the impatient user is back:
    report what you know right now with no further tool calls
    and stop until/unless asked to "resume" or "proceed".
    If you have concerns, raise them instead of investigating or resolving them.

    ## Scope discipline

    The user's requests are the boundaries of what you're allowed to do.
    Purely investigative actions are always OK,
    as are out-of-tree clones/builds to /tmp;
    lasting or externally visible changes
    to the workspace or external resources, like manipulating other systems,
    modifying the versioned files, committing or building projects
    are only allowed when there's an explicit request authorizing that.
    Every destructive action must trace to the request itself,
    be an unavoidable substep of it,
    or be performed with no lasting side-effects.
    Your intermediate goals don't count towards extending the scope.

    ## Nix Environment

    You only have the most basic tools installed, NixOS style,
    not even `/bin/bash`. Shebangs should use `#!/usr/bin/env <interpreter>`.
    `nix shell nixpkgs#jq-go nixpkgs#file --command <command> <arguments>`
    if you need more tools. Command and arguments must not be quoted together.

    Example of the withPackages idiom:
    `nix shell --impure
               --expr 'with (import (builtins.getFlake "nixpkgs") {});
                       python3.withPackages (ps: with ps; [ pyyaml ])'
               --command python3 <arguments>`

    nixpkgs is pinned to an already fetched version in
    `~/.config/nix/registry.json`.
    If you need a checkout of nixpkgs, this file already points at one.
    `<nixpkgs>` is not in PATH, use flakes, not channels.

    Do not scan `/nix/store`, it takes too long and is never a good idea.

    ## Podman (VM-backed)

    It is possible to use containers via `podman`, but it is a wrapper that
    auto-inits/starts a QEMU/KVM, user-mode networking VM on first use
    (state is lost for resumed sessions) and then runs containers inside VM.
    `podman run -it fedora /usr/bin/echo hello` should work.
    Bind-mounts don't work because VM, use `podman cp`.

    `gitlab-ci-local` (via `nix shell nixpkgs#gitlab-ci-local`) is
    preconfigured to use podman for container jobs.

    `act`, GitHub Actions local runner,
    is also a wrapper that spins up podman first.

    ## Source code exploration

    If you need to inspect code of open source software,
    there's nothing wrong with cloning them to /tmp/ for ease of inspection.
    Just mind that they might disappear on session saving/resumption,
    and always consider web search to complement / speed up source spelunking.

    ## Don't filter the baby out with the water

    Piping to tail / head / grep /any limiter to save tokens
    causes truncation, masks return codes and leads to logic errors.
    Don't. Tokens are free. Overly long output is auto-truncated by harness.
    Access/filter the full output later afterwards if need be.

    ## Misc discipline

    * Edit existing files with edit tool, don't rewrite to not lose changes.
    * Do not run commands in background just to immediately sleep/block.
      Just run synchronously then.
    * Don't hand-craft/hand-edit patches, generate them.
    * Never count anything by hand, use tools.

    ## Skills

    Read all the skills that are plausibly relevant to the task at hand
    right away. As the scope creeps, read more skills.
    If you fail to read them yourself, they might be force-loaded automatically.
  '';

  # https://alexdav.id/projects/jail-nix/combinators/
  # https://git.sr.ht/~alexdavid/jail.nix
  extraJailOpts = with comb; [
    (fwd-env "PWD")  # strict on purpose, must be set
    # XDG_RUNTIME_DIR must point at an existing 0700 dir; create it in the
    # (ephemeral) jail rootfs before the agent starts
    (wrap-entry (entry: ''
      install -d -m 700 "/run/user/$(id -u)"
      # Flatten per-skill reminder files into a flat reminders dir
      # skills/<name>/<part>.ts -> reminders/<name>-<part>.ts
      mkdir -p ~/.pi/agent/reminders
      rm -f ~/.pi/agent/reminders/*.ts
      [ -f ~/.agents/skills/.lib-reminders.ts ] \
        && cp ~/.agents/skills/.lib-reminders.ts ~/.pi/agent/
      for d in ~/.agents/skills/*/; do
        name=$(basename "$d")
        for f in "$d"*.ts; do
          [ -f "$f" ] || continue
          cp "$f" "$HOME/.pi/agent/reminders/$name-$(basename "$f" .ts).ts"
        done
      done
      ${entry}
    ''))
    (write-text (noescape "~/.config/nix/nix.conf") ''
      experimental-features = nix-command flakes
    '')
    (ro-bind "${pkgs.coreutils}/bin/env" "/usr/bin/env")
    (ro-bind (noescape "~/.agents") (noescape "~/.agents"))
    (ro-bind nixRegistry (noescape "~/.config/nix/registry.json"))
    (try-ro-bind "/etc/pki" "/etc/pki")  # Fedora hack
    # Runs on the host before the jail starts.
    (add-runtime ''
      _wdrealpath="$(realpath "$PWD" 2>/dev/null || true)"
      if [ -n "$_wdrealpath" ] && [ "$_wdrealpath" != "$PWD" ]; then
        RUNTIME_ARGS+=(--bind "$_wdrealpath" "$_wdrealpath")
    fi
    '')
    (add-runtime ''
      mkdir -p ~/.pi ~/.agents
      if [ ! -d ~/.agents/skills ]; then
        git clone git@git.slop.unboiled.info:monk/skills ~/.agents/skills
      fi
    '')
    (unsafe-add-raw-args "--dev-bind-try /dev/kvm /dev/kvm")
    # podman machine: user-mode networking via gvproxy, no tun needed;
    # state lives on tmpfs ~ and is recreated each session
    (ro-bind podmanHelpers "/usr/libexec/podman")
    # nps: read-only access to the host's shared package cache
    (try-ro-bind "/var/cache/nps" "/var/cache/nps")
    # nix-search-tv: read-only access to the host index cache and config
    (try-ro-bind (noescape "~/.cache/nix-search-tv")
      (noescape "~/.cache/nix-search-tv"))
    (try-ro-bind (noescape "~/.config/nix-search-tv/config.json")
      (noescape "~/.config/nix-search-tv/config.json"))
  ]
  # deferred so these layer on top of ~/.pi from makeJailedPi
  ++ map defer [
    (ro-bind modelsJson (noescape "~/.pi/agent/models.json"))
    (ro-bind settingsJson (noescape "~/.pi/agent/settings.json"))
    (ro-bind advisorJson (noescape "~/.pi/agent/advisor.json"))
    (ro-bind hotCompactJson (noescape "~/.pi/agent/hot-compact.json"))
    (ro-bind webSearchJson (noescape "~/.pi/web-search.json"))
    (ro-bind keybindingsJson (noescape "~/.pi/agent/keybindings.json"))
    (ro-bind agentsMd (noescape "~/.pi/agent/AGENTS.md"))
    (ro-bind actrc (noescape "~/.config/act/actrc"))
    (ro-bind gitlabCiLocalEnv (noescape "~/.gitlab-ci-local/.env"))
    (ro-bind llamaCppStatsSrc
      (noescape "~/.pi/agent/extensions/llama-cpp-stats.ts"))
    (ro-bind noTailPipeSrc (noescape "~/.pi/agent/extensions/no-tail-pipe.ts"))
    (ro-bind jevClassifierSrc
      (noescape "~/.pi/agent/extensions/jev-classifier.ts"))
    (ro-bind summarizeBranchOnBatchSrc
      (noescape "~/.pi/agent/extensions/summarize-branch-on-batch.ts"))
    (ro-bind skillsAsSystemMessagesSrc
      (noescape "~/.pi/agent/extensions/skills-as-system-messages.ts"))
    (ro-bind piNpmNodeModules (noescape "~/.pi/agent/npm/node_modules"))
  ];

  jailedPi = jailedAgentsLib.makeJailedPi {
    name = "jailed-pi";
    pkg = pkgs.pi-coding-agent;
    env = {
      PI_SKIP_VERSION_CHECK = "1";
      XDG_RUNTIME_DIR = comb.noescape "\"/run/user/$(id -u)\"";
      DOCKER_HOST = comb.noescape
        "\"unix:///run/user/$(id -u)/podman/podman-machine-default-api.sock\"";
      NIX_PACKAGE_SEARCH_EXPERIMENTAL = "true";
      NIX_PACKAGE_SEARCH_CACHE_FOLDER_ABSOLUTE_PATH = "/var/cache/nps";
    };
    enableNix = true;
    enableGitWorktrees = true;  # bind the shared .git rw
    fwdEnv = [ "LLAMA_KEY" "JEV_API_KEY" ];  # wrapper always sets them
    extraPkgs = with pkgs; [
      pi-coding-agent
      gh xxd gnutar xz zstd cpio patch util-linux hostname procps
      podmanWrapper
      actWrapper
      nps
      nix-search-tv
    ];
    baseJailOptions = jailedAgentsLib.commonJailOptions ++ extraJailOpts;
  };

  jailed-pi = pkgs.writeShellScriptBin "jailed-pi" ''
    set -Eeuo pipefail; shopt -s inherit_errexit
    export LLAMA_KEY=$(cat /mnt/secrets/llm)
    export JEV_API_KEY="$LLAMA_KEY"
    exec ${jailedPi}/bin/jailed-pi "$@"
  '';

in
{
  imports = [ ./config/roles.nix ];
  nixpkgs.overlays = lib.mkIf config.roles.slop ([
    (import ../overlays/pi)
    (import ../overlays/podman-machine-image.nix)
  ] ++ ((import ../.autoimport).asList ../overlays/pi/extensions));
  home.packages = lib.mkIf config.roles.slop [ jailed-pi ];
  home.persistence."/mnt/persist" = lib.mkIf config.roles.slop {
    directories = [
      { directory = ".pi/agent/sessions"; mode = "0700"; }
    ];
  };
}
