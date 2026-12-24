;;; page.scm -- the page around the text, if there is no other. {{...}} is replaced: see site.scm.

(export standard-page)

(define standard-page "<!DOCTYPE html>
<html lang='en'>
<head>
<meta charset='utf-8'>
<meta name='viewport' content='width=device-width, initial-scale=1'>
<title>{{title}} - {{site}}</title>
<style>
body { margin: 0; font: 16px/1.5 system-ui, sans-serif; display: flex; color: #222; background: #fff; }
nav { flex: 0 0 15em; box-sizing: border-box; height: 100vh; overflow: auto; position: sticky; top: 0; padding: 1em; background: #f4f4f1; }
nav ul { list-style: none; margin: 0; padding: 0 0 0 .8em; } nav > ul { padding: 0; }
nav b { color: #000; } nav ul ul { font-size: 85%; }
main { flex: 1; min-width: 0; max-width: 50em; padding: 1em 2em 4em; }
a { color: #0b57a4; text-decoration: none; } a:hover { text-decoration: underline; }
pre { overflow: auto; padding: .7em 1em; background: #f4f4f1; border-left: 3px solid #ccc; }
code { font: 87%/1.4 ui-monospace, monospace; } p code, li code, td code { background: #f4f4f1; }
table { border-collapse: collapse; } td, th { border: 1px solid #ddd; padding: .2em .6em; text-align: left; vertical-align: top; }
.right { text-align: right; } .center { text-align: center; }
blockquote { margin-left: 0; padding-left: 1em; border-left: 3px solid #ccc; color: #555; }
@media (max-width: 50em) { body { display: block; } nav { height: auto; position: static; } }
</style>
</head>
<body>
<nav>{{menu}}</nav>
<main>
{{content}}
</main>
</body>
</html>
")
