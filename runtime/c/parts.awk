# Cut a generated C file into its parts, so that gcc need not read all of it for each of them:
#     FILE=dir/prog.c TO=directory/ awk -f parts.awk dir/prog.c       writes directory/0/prog.c, directory/1/prog.c ...
# They begin with what comes before the first part. By #line, messages and debuggers speak of the one file.
function line(n) { return "#line " n " \"" file "\"\n" }
function next_part() { if (parts) close(out); out = ENVIRON["TO"] parts++ "/" base }
BEGIN { parts = 0; file = base = ENVIRON["FILE"]; sub(/.*\//, "", base); gsub(/["\\]/, "\\\\&", file); head = line(1) }
NR == 1 {               # all directories at once, as a process for each took longer than the rest: 0 to n if it begins with "/* PARTS=n.", n > 1
    n = $2 ~ /^PARTS=/ ? substr($2, 7) + 0 : 1; for (i = 0; i == 0 || n > 1 && i <= n; i++) dirs = dirs " " i
    system("cd \"$TO\" && mkdir" dirs) }
/^#if IN_PART\(/ { next_part(); printf "%s", head line(NR) > out }
{ if (parts) print > out; else head = head $0 "\n" }
END { if (!parts) { next_part(); printf "%s", head > out } }        # all of it is one part
