(import (scheme base) (scheme write) (my effects))
(write (list (get) state table (lookup 'a) (hook 1)))
(newline)
