/* Allocate and drop many perfect binary trees while one large tree stays
   alive (Computer Language Benchmarks Game): malloc and free, node by node. */
#include <stdio.h>
#include <stdlib.h>

struct node {
    struct node *left, *right;
};

static struct node *make_tree(long depth)
{
    struct node *node = malloc(sizeof *node);
    if (depth == 0) {
        node->left = node->right = NULL;
    } else {
        node->left = make_tree(depth - 1);
        node->right = make_tree(depth - 1);
    }
    return node;
}

static void free_tree(struct node *tree)
{
    if (tree->left) {
        free_tree(tree->left);
        free_tree(tree->right);
    }
    free(tree);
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
static long tree_test(long depth)
{
    struct node *tree = make_tree(depth);
    long nodes = count_nodes(tree);
    free_tree(tree);
    return nodes;
}

#define MIN_DEPTH 4

int main(int argc, char **argv)
{
    long max_depth = argc > 1 ? atol(argv[1]) : 16;
    report(1, max_depth + 1, tree_test(max_depth + 1));
    struct node *long_lived = make_tree(max_depth);
    for (long depth = MIN_DEPTH; depth <= max_depth; depth += 2) {
        long iterations = 1L << (max_depth - depth + MIN_DEPTH);
        long nodes = 0;
        for (long i = 0; i < iterations; i++)
            nodes += tree_test(depth);
        report(iterations, depth, nodes);
    }
    report(1, max_depth, count_nodes(long_lived));
    free_tree(long_lived);
    return 0;
}
