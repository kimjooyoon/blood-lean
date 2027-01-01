/^Call graph:/ { active=1; next }
/^Total number|^Sort by top/ { exit }
!active || !match($0,/[0-9]+ /) { next }
{
    count=substr($0,RSTART,RLENGTH)+0
    indent=RSTART
    frame=substr($0,RSTART+RLENGTH)
    sub(/  .*/,"",frame)
    sub(/^blood\$leaner_leaner\./,"",frame)
    sub(/\$.*/,"",frame)
    if (frame=="check_single_decl") {
        level=indent
        total+=count
    } else if (!level || indent<=level) {
        level=0
        next
    }
    if (indent>level) {
        key=parent[indent-2]
        if (!key) exit 2
        time[key]-=count
    }
    time[frame]+=count
    parent[indent]=frame
}
END {
    for (name in time) {
        if (time[name]<0) exit 3
        if (time[name] && name ~ /^Hc\.[a-zA-Z0-9_]+$/) print time[name],name
        sum+=time[name]
    }
    if (!sum || sum!=total) exit 4
    print total,"TOTAL"
}
