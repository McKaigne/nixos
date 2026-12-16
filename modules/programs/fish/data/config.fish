function fish_greeting
    if test -t 1
        # microfetch uses ANSI palette slots; foot's Noctalia theme maps them.
        # Lines are cut to the window width with an ellipsis, so a long
        # hardware name doesn't wrap under the logo. Intel's brand string is
        # trimmed to the model ("Core i5-1135G7"), without its base clock.
        for line in (env -u NO_COLOR microfetch)
            if string match -q '*Intel(R)*' -- $line
                set line (string replace -r 'Intel\(R\) (Core)\(TM\) ' '$1 ' -- $line)
                set line (string replace -ar '\d+th Gen |\s*@ [\d.]+GHz(?= @)' '' -- $line)
            end
            if test (string length --visible -- $line) -gt $COLUMNS
                printf '%s\e[0m\n' (string shorten --max $COLUMNS -- $line)
            else
                printf '%s\n' $line
            end
        end
    end
end

if status is-interactive
    set -gx GPG_TTY (tty)

    # foot reflows the screen itself on a resize, and fish doesn't know it,
    # so both redrew the two-line prompt and every resize left a copy behind.
    if string match -q 'foot*' -- $TERM
        set -g fish_handle_reflow 0
    end

    # Append user-writable bins after Nix system paths so they cannot shadow system tools.
    if test -d "$HOME/.bun"
        set -gx BUN_INSTALL "$HOME/.bun"
        fish_add_path -a $BUN_INSTALL/bin
    end

    if test -d "$HOME/.opencode/bin"
        fish_add_path -a "$HOME/.opencode/bin"
    end
end
