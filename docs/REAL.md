# What twelve real programs spend their instructions on

December 2026. [bench/real](../bench/real/README.md) has twelve programs of the size and kind that people write: a diff, a JSON reader and writer, Markdown, type inference,
queries, a spreadsheet, and so on. They were written before we looked at what Tower compiles well. This page says where Tower's instructions go in them, what could be
saved, and how that was counted. [FASTER.md](FASTER.md) asks the same about ecraven's benchmarks.

**In short.** Two thirds of the instructions are not in the programs themselves but in the library and the runtime. The largest cost that can be removed is that of short strings: a `substring` of two
characters takes 323 instructions, in Chez 101. Then come characters through string ports, and the collector.

"Measured" is counted. "Estimate" is a count multiplied by a cost that we think possible but have not built. **None of the cures below is built**, so the savings are upper bounds.
Calls of unknown procedures, loops whose variables go through memory, and the inlining of `map` and of record accesses are left out: others work on them.

## The list

The twelve programs together execute 53.9 G instructions. "Saved" is the number of calls, times our cost minus that of Chez for the same operation, unless it is marked as an estimate.

| | cause | saved | of the sum | who gains |
|--:|---|--:|--:|---|
| 1 | `substring`, `string-copy`, `string-append` of short strings | 2.8 G | 5.2% | markdown (about a third of it), infer, pratt, json |
| 2 | `write-char`, `write-string`, `read-char`, `peek-char` on string ports | 2.3 G | 4.2% | json, markdown, infer, pratt, diff |
| 3 | the collector | 2 G, estimate | 4% | json, sheet, events, query, markdown |
| 4 | tests of tags: 4 instructions where 3 would do | at most 1.8 G | 3.3% | all |
| 5 | `equal?` of strings, also inside `member` | 1.4 G, estimate | 2.6% | sheet, markdown, pratt |
| 6 | `string->list`, `list->string` | 1.4 G, half of it an estimate | 2.6% | query, pratt, markdown, json |
| 7 | comparisons of three flonums, `min` and `max` of flonums | 0.6 G, estimate | 1.1% | kdtree only, but some 15% of it |
| 8 | classes and case of characters | 0.4 G, estimate | 0.7% | query, pratt, json |
| 9 | `apply` with a short list | 0.3 G, estimate | 0.6% | minilang, kdtree |
| 10 | `cons*` | 0.2 G | 0.4% | pratt |

## The cures

1. **Short strings.** 10.4 M calls of `substring` or `string-copy`, 1.5 M of `string-append` (two short strings: 582 instructions, Chez 225). A copy goes through `string-copy` with a list for its range,
   `%subtext`, `rt_make_string`, `%text-copy!` and `string-copy!`, and each of them checks again. *Cure:* a clause of `substring` for its three arguments, one check of the range, then one
   primitive that allocates and copies. With 20 characters we are level with Chez (309 and 358): it is the fixed cost, not the copying.
2. **String ports.** `write-char` 81 instructions (Chez 24), `write-string` of 5 characters 431 (188), `read-char` 83 (16), `peek-char` 79 (13); 11.2, 4.0, 5.4 and 4.4 M calls. `write-string` alone is 1.0 G of the
   2.3 G: `write-char` has a quick way, `write-string` has none and goes through `%output`, claim, `%put-substring`, `%reserve!`, `string-copy!`, unclaim. *Cure:* a quick way for it, too.
3. **The collector.** Per byte copied it executes 4.5 instructions in json, 4.7 in sheet, 3.7 in query and events, but 1.1 in markdown, whose objects are larger: small objects are dear. *Cure:* a cheaper
   way for them, or a larger heap. The estimate assumes half the work; neither was tried.
4. **Tests of tags.** `(w & 7) == tag` becomes mov, and, cmp, jne. `((w - tag) & 7) == 0` should become lea, test, jne. The programs execute 1.8 G tests with a tag other than 0: 768 M for pairs, 374 for records, 337 for
   strings, 172 for vectors, 130 for closures.
5. **`equal?`.** 21.6 M calls, about 110 instructions each, through `r7:equal?`, `%equal-leaves?`, `%text=?` and `string=?`. The estimate assumes 45. We are ahead of Chez here (124 and 194 for two strings of 5).
6. **Strings and lists of characters.** `string->list` costs 44 per character (Chez 13); `list->string` calls the general `string-set!` for each. *Cure:* loops that check once, before they start.
7. **Flonums.** `(<= a b c)` costs 293 instructions with flonums and 37 with fixnums; `min` of two flonums 219. The clauses for two and three operands know fixnums only.
8. **Characters.** 18.7 M calls of `char-alphabetic?` and its like, 20 to 36 instructions each. *Cure:* a table for ASCII, inline.

### Two mechanisms without a number

- **Tests of record types** are the largest single mechanism we looked at: 374 M at 9 instructions, 3.4 G or 6.3% of the sum. We did not count how many of them repeat an earlier one, so there is no saving to give. Repeats
  exist in the hottest procedures: the compiler knows a type inside a branch but forgets it where the branches meet, so `string-copy` tests its string and its characters twice. *Cure:* keep the
  facts across joins. The types of the library need one more load, as they sit in a cell.
- **Tests of space:** 1.18 G at 4 to 5 instructions, about 10% of the sum. One of the five loads the constant address of `vm.reserve` into a register; if the comparison could hold it, up to 1.2 G would go.
  Another way: 303 M of them, a quarter, are made on entry to paths that then take no space and only return (counted for the branch `lazy-tests`, on b3bbf9c). This is an upper bound, too: about 1.5 G at 5 instructions,
  0.7 to 4.9% of a program. The two savings overlap.

## Not worth it now

- **Closures.** 44 M are made, 27 M of them in minilang; making them costs some 0.3 G (estimate).
- **`assq`** takes 1.6 G, but at 16 instructions per element (Chez 18): the programs chose that algorithm.
- **Hash tables.** With strings as keys 270 instructions, Chez 284. With symbols 169 and 74, but few calls.
- **Lists of rest arguments** made by the runtime: less than 0.5 M are left.
- **Large integers** were 80% of rsa, which needed 1.06 times the time of Chez. With loops on words ([NUMBERS.md](NUMBERS.md)) it executes half as many instructions, and
  needs 0.51 times the time of Chez.

## Who spends it

Percent of the instructions of each program; empty is less than half a percent.

| | all, G | % | diff | markdown | pratt | query | minilang | events | squeeze | kdtree | json | infer | rsa | sheet |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| own code | 18.70 | 34.7 | 68 | 20 | 35 | 23 | 48 | 47 | 79 | 51 | 16 | 32 | 1 | 8 |
| substring, string-copy, string-append | 4.62 | 8.6 | 4 | 41 | 7 |  |  |  | 1 |  | 6 | 16 |  | 5 |
| map, for-each, append, fold, length and other lists | 4.33 | 8.0 | 2 | 5 | 11 | 12 | 14 | 2 |  | 3 | 4 | 21 |  | 21 |
| collector | 4.15 | 7.7 | 3 | 9 | 4 | 10 | 2 | 11 | 2 | 6 | 28 | 3 |  | 14 |
| bignums | 3.44 | 6.4 |  |  |  | 5 |  |  | 6 |  |  |  | 80 |  |
| equal?, string=?, member | 2.87 | 5.3 |  | 9 | 13 | 3 |  |  |  |  | 3 |  |  | 36 |
| characters to and from string ports | 2.63 | 4.9 | 4 | 7 | 7 |  |  |  | 3 |  | 24 | 8 |  |  |
| arithmetic in procedures | 2.47 | 4.6 | 2 | 1 | 3 | 6 | 1 | 10 | 5 | 28 |  | 4 | 7 | 1 |
| assq, assv, memq, memv | 1.71 | 3.2 |  |  | 1 |  | 23 |  |  |  |  | 7 |  |  |
| string <-> list, string-for-each | 1.67 | 3.1 | 2 | 4 | 7 | 12 |  |  |  |  | 5 | 1 |  | 1 |
| hash tables | 1.36 | 2.5 | 4 |  | 4 | 11 |  |  |  |  |  | 2 |  | 9 |
| other | 1.20 | 2.2 | 1 |  | 3 | 3 | 2 | 1 | 2 | 2 | 2 | 2 | 9 | 1 |
| characters: classes, case | 1.08 | 2.0 | 2 |  | 2 | 12 |  |  |  |  | 3 |  |  | 1 |
| sorting | 0.67 | 1.2 |  |  |  | 1 |  | 13 |  | 8 |  |  |  |  |
| apply and rest lists in C | 0.49 | 0.9 |  |  |  |  | 5 |  | 1 | 2 | 1 |  |  |  |
| call/cc, dynamic-wind, guard, stack pieces | 0.47 | 0.9 |  |  |  | 1 | 5 |  |  |  |  | 2 |  | 2 |
| exp, log | 0.45 | 0.8 |  |  |  |  |  | 15 |  | 1 |  |  |  |  |
| numbers to and from text | 0.40 | 0.7 |  |  | 1 |  |  |  | 1 |  | 3 |  | 3 | 2 |
| UTF-8 of string ports | 0.38 | 0.7 |  |  | 1 |  |  |  |  |  | 5 | 2 |  |  |

**Why sheet is fast:** 10.57 M calls of `equal?`, 1.16 G of its 3.21 G instructions, nearly all on short strings, where we need fewer instructions than Chez and Gambit. That explains part of its lead; the published ratio also contains a
mistake, see [the results](../bench/real/README.md#results).

## How it was counted

- **Version:** 95f25ae, whose library, runtime and compiler are those of main d9bcba9. Full inputs, `TOWER_CORES=1`; all twelve outputs were right.
- **Instructions** per procedure: `tools/count-blocks`; with `KINDS=1` also how often each is entered. What libc executes is not in it, so long copies look cheaper than they are.
- **Tests, frames, objects:** counters in the macros of `vm.h` and `word.h`, in a private copy. Tests that gcc then drops are counted as well.
- **Cost of one operation,** in the three systems: a loop was single-stepped with 240 and with 40 turns, and the empty loop subtracted. Chez folded some of these loops to nothing (`string-ref`, classes of characters, fields of records,
  comparisons of flonums), so there is no comparison for them, and rows 7 and 8 are estimates.
- **Cost of an inline test:** read from the machine code of small procedures. Inside loops gcc keeps some of it in registers.
- **Not known:** how many instructions Chez needs for a whole program, and whether cache misses or wrong predictions matter. The processor's counters are closed to us here (`perf_event_paranoid` is 3), and stepping through whole programs is too slow.
