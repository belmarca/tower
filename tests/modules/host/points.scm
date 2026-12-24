(export make-point point? norm)
(host-declare (c "#include <math.h>" "struct point { double x, y; };"))
(define-host-struct point (c "struct point") (x double) (y double))
(define-host (norm (p point)) double (c "hypot(p->x, p->y)"))
