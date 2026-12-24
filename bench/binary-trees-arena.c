/* binary-trees.c with a bump allocator: every tree gets an arena, which is
   emptied in one step when the tree is dropped. */
#include <stdio.h>
#include <stdlib.h>

struct node {
    struct node *left, *right;
};

/* An arena is a list of chunks, of which those after `current` are unused. */
#define CHUNK_NODES 65536

struct chunk {
    struct chunk *next;
    struct node nodes[CHUNK_NODES];
};

struct arena {
    struct chunk *first, *current;
    long used;                          /* nodes used in the current chunk */
};

static struct chunk *new_chunk(void)
{
    struct chunk *chunk = malloc(sizeof *chunk);
    chunk->next = NULL;
    return chunk;
}

static void arena_init(struct arena *arena)
{
    arena->first = arena->current = new_chunk();
    arena->used = 0;
}

static void arena_reset(struct arena *arena)
{
    arena->current = arena->first;
    arena->used = 0;
}

static void arena_free(struct arena *arena)
{
    for (struct chunk *chunk = arena->first, *next; chunk; chunk = next) {
        next = chunk->next;
        free(chunk);
    }
}

static struct node *new_node(struct arena *arena)
{
    if (arena->used == CHUNK_NODES) {
        if (!arena->current->next) arena->current->next = new_chunk();
        arena->current = arena->current->next;
        arena->used = 0;
    }
    return &arena->current->nodes[arena->used++];
}

static struct node *make_tree(struct arena *arena, long depth)
{
    struct node *node = new_node(arena);
    if (depth == 0) {
        node->left = node->right = NULL;
    } else {
        node->left = make_tree(arena, depth - 1);
        node->right = make_tree(arena, depth - 1);
    }
    return node;
}

static long count_nodes(const struct node *tree)
{
    return tree->left ? 1 + count_nodes(tree->left) + count_nodes(tree->right) : 1;
}

static void report(long count, long depth, long nodes)
{
    printf("%ld trees of depth %ld, nodes: %ld\n", count, depth, nodes);
}

/* Make a tree, count its nodes, and drop it. */
static long tree_test(struct arena *arena, long depth)
{
    long nodes = count_nodes(make_tree(arena, depth));
    arena_reset(arena);
    return nodes;
}

#define MIN_DEPTH 4

int main(int argc, char **argv)
{
    long max_depth = argc > 1 ? atol(argv[1]) : 16;
    struct arena lasting, temporary;
    arena_init(&lasting);
    arena_init(&temporary);
    report(1, max_depth + 1, tree_test(&temporary, max_depth + 1));
    struct node *long_lived = make_tree(&lasting, max_depth);
    for (long depth = MIN_DEPTH; depth <= max_depth; depth += 2) {
        long iterations = 1L << (max_depth - depth + MIN_DEPTH);
        long nodes = 0;
        for (long i = 0; i < iterations; i++)
            nodes += tree_test(&temporary, depth);
        report(iterations, depth, nodes);
    }
    report(1, max_depth, count_nodes(long_lived));
    arena_free(&temporary);
    arena_free(&lasting);
    return 0;
}
