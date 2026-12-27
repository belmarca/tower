# times.sh -- part of run.sh, after the test: the same programs made by gsc, and the time of both, best of 5.
i=10; sources=
for f in "$@"; do cp "$f" "g$i.scm"; sources="$sources g$i.scm"; i=$((i + 1)); done        # gsc wants no ~ in names
cat > g99.scm <<'END'
(gerbil-runtime-init! '("gerbil/runtime"))
(apply all#main (cdr (command-line)))
END
cp all.scm g98.scm
GERBIL_BUILD_PREFIX=$gambit "$gambit/bin/gsc" "-:~~lib=$gambit/lib,~~include=$gambit/include,~~bin=$gambit/bin" -exe -o gsc -e '(include "~~lib/_gambit#.scm")' \
    -e '(define-cond-expand-feature|gerbil-separate-compilation|)' $sources g98.scm g99.scm > log 2>&1 || fail "gsc" log
for p in $programs; do
    for e in gsc tower; do for k in 1 2 3 4 5; do python3 -c '
import resource, subprocess, sys
subprocess.run(sys.argv[1:], stdout=subprocess.DEVNULL, check=True); print("%.2f" % resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime)' ./$e $p $n; done | sort -n | head -1; done |
    tr '\n' ' ' | awk -v p=$p '{printf "%-8s gsc %5.2f s   tower %5.2f s   %4.2f times as fast\n", p, $1, $2, $1 / $2}'
done
