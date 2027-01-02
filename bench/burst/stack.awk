/^Sort by top of stack, same collapsed/ { inside = 1; next }
/^Binary Images/ { inside = 0 }
inside && /\(in arena\)/ && $NF ~ /^[0-9]+$/ {
    sub(/^blood\$leaner_leaner\./, "", $1)
    sub(/\$[0-9a-f]{32}$/, "", $1)
    printf "%s\t%s\t%d\n", name, $1, $NF
    if (++n == 3) exit
}
END { if (n == 0) exit 1 }
