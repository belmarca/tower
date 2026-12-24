/* The n-body simulation from the Computer Language Benchmarks Game: the Sun
   and the four giant planets, one struct of doubles per body. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

#define PI 3.141592653589793
#define SOLAR_MASS (4.0 * PI * PI)
#define DAYS_PER_YEAR 365.24
#define BODY_COUNT 5

struct body {
    double x, y, z, vx, vy, vz, mass;
};

/* Velocities are given per day, masses relative to the Sun. */
#define PLANET(x, y, z, vx, vy, vz, mass)                                    \
    { x, y, z, (vx) * DAYS_PER_YEAR, (vy) * DAYS_PER_YEAR,                   \
      (vz) * DAYS_PER_YEAR, (mass) * SOLAR_MASS }

static struct body bodies[BODY_COUNT] = {
    PLANET(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0),                              /* Sun */
    PLANET(4.84143144246472090, -1.16032004402742839, -0.103622044471123109, /* Jupiter */
           0.00166007664274403694, 0.00769901118419740425, -0.0000690460016972063023,
           0.000954791938424326609),
    PLANET(8.34336671824457987, 4.12479856412430479, -0.403523417114321381, /* Saturn */
           -0.00276742510726411831, 0.00499852801234917238, 0.0000230417297573763929,
           0.000285885980666130812),
    PLANET(12.8943695621391310, -15.1111514016986312, -0.223307578892655734, /* Uranus */
           0.00296460137564761618, 0.00237847173959480950, -0.0000296589568540237556,
           0.0000436624404335156298),
    PLANET(15.3796971148509165, -25.9193146099879641, 0.179258772950371181, /* Neptune */
           0.00268067772490389322, 0.00162824170038242295, -0.0000951592254519715870,
           0.0000515138902046611451),
};

static double square(double x) { return x * x; }

/* Give the Sun the momentum that makes the total momentum zero. */
static void offset_momentum(void)
{
    double px = 0.0, py = 0.0, pz = 0.0;
    for (int i = 0; i < BODY_COUNT; i++) {
        const struct body *b = &bodies[i];
        px += b->vx * b->mass;
        py += b->vy * b->mass;
        pz += b->vz * b->mass;
    }
    bodies[0].vx = -px / SOLAR_MASS;
    bodies[0].vy = -py / SOLAR_MASS;
    bodies[0].vz = -pz / SOLAR_MASS;
}

static double energy(void)
{
    double e = 0.0;
    for (int i = 0; i < BODY_COUNT; i++) {
        const struct body *a = &bodies[i];
        e += 0.5 * a->mass * (square(a->vx) + square(a->vy) + square(a->vz));
        for (int j = i + 1; j < BODY_COUNT; j++) {
            const struct body *b = &bodies[j];
            double dx = a->x - b->x, dy = a->y - b->y, dz = a->z - b->z;
            e -= a->mass * b->mass / sqrt(dx * dx + dy * dy + dz * dz);
        }
    }
    return e;
}

static void advance(double dt)
{
    for (int i = 0; i < BODY_COUNT; i++) {
        struct body *a = &bodies[i];
        for (int j = i + 1; j < BODY_COUNT; j++) {
            struct body *b = &bodies[j];
            double dx = a->x - b->x, dy = a->y - b->y, dz = a->z - b->z;
            double d2 = dx * dx + dy * dy + dz * dz;
            double magnitude = dt / (d2 * sqrt(d2));
            double ma = a->mass * magnitude, mb = b->mass * magnitude;
            a->vx -= dx * mb;
            a->vy -= dy * mb;
            a->vz -= dz * mb;
            b->vx += dx * ma;
            b->vy += dy * ma;
            b->vz += dz * ma;
        }
    }
    for (int i = 0; i < BODY_COUNT; i++) {
        struct body *b = &bodies[i];
        b->x += dt * b->vx;
        b->y += dt * b->vy;
        b->z += dt * b->vz;
    }
}

/* Energies are about -0.169; print nine decimals, as an integer. */
static void print_energy(void)
{
    printf("%ld\n", (long)(1e9 * energy()));
}

int main(int argc, char **argv)
{
    long steps = argc > 1 ? atol(argv[1]) : 5000000;
    offset_momentum();
    print_energy();
    for (long i = 0; i < steps; i++)
        advance(0.01);
    print_energy();
    return 0;
}
