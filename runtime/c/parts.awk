# Cut a generated C file into its parts, so that gcc need not read all of it for each of them:
#     FILE=dir/prog.c TO=directory/ awk -f parts.awk dir/prog.c       writes directory/0/prog.c, directory/1/prog.c ...
# They begin with what comes before the first part. By #line, messages and debuggers speak of the one file.
# directory/0/text is the same without what only says where the part is in that file.
function line(n) { return "#line " n " \"" file "\"\n" }
function start_part() {
    if (parts) { close(out); close(text) }
    out = ENVIRON["TO"] parts "/" base; text = ENVIRON["TO"] parts "/text"
    system("mkdir \"$TO\"" parts++)
    printf "%s%s", line(1), head > out; printf "%s", head > text
}
BEGIN { parts = 0; file = base = ENVIRON["FILE"]; sub(/.*\//, "", base); gsub(/["\\]/, "\\\\&", file) }
/^#if IN_PART\(/ { start_part(); printf "%s%s\n", line(NR), $0 > out; next }
{ if (parts) { print > out; print > text } else head = head $0 "\n" }
END { if (!parts) start_part() }                                   # all of it is one part
