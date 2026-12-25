/* Finds the Daily Garden puzzles: the search half of make_puzzles.py, in C for speed.
 *
 * A puzzle is a winter position in which your neighbour has finished planting and you have
 * three seeds left to plant. Positions come from games between casual players. Every way of
 * planting the three seeds is tried, and a position is kept only if
 *   - few ways reach the best result (the scores are then set so that only those win),
 *   - taking the best-looking planting three times in a row does not find one,
 *   - every winning way costs the neighbour points,
 *   - the best result is clearly better than doing nothing.
 *
 * The rules are the version 1 rules, as in reference/rules.py. make_puzzles.py checks every
 * puzzle again with that reference, and the game's tests replay every solution in engine/.
 *
 * Prints one puzzle per line: cells|protected|seeds|your score,neighbour's|solution|winners
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

enum { EMPTY, SUNFLOWER, MINT, HIVE, ROSE, FERN, LETTUCE, POND };
#define N 49
#define POND_CELL 18
#define MIN_FREE 8
#define MAX_FREE 30
#define MAX_WINNERS 8
#define MIN_GAIN 4       /* best result minus the result of planting nothing */
#define TIE_WIDTH 4

static const int STOCK[6] = {3, 3, 2, 2, 2, 2};
static const int POINTS[8] = {0, 1, 0, 0, 3, 2, 2, 0};
static const char LETTER[8] = ".SMHRFL~";
static const char *ORDER[2] = {"ABBAAB", "BAABBA"};

typedef struct {
    uint8_t kind[N], compost[N], exempt[N];
    int8_t owner[N];
    int stock[2][6];
    int score[2];
} State;

static int orth[N][4], orth_n[N], reach[N][13], reach_n[N];
static uint64_t rng_state;

static unsigned rnd(unsigned n) {
    rng_state ^= rng_state << 13;
    rng_state ^= rng_state >> 7;
    rng_state ^= rng_state << 17;
    return (unsigned)((rng_state >> 11) % n);
}

static void build_tables(void) {
    for (int i = 0; i < N; i++)
        for (int j = 0; j < N; j++) {
            int d = abs(i / 7 - j / 7) + abs(i % 7 - j % 7);
            if (d == 1) orth[i][orth_n[i]++] = j;
            if (d >= 1 && d <= 2) reach[i][reach_n[i]++] = j;
        }
}

static int mint_value(const State *s, int cell, int p) {
    int v = 0, crowd = 0;
    for (int i = 0; i < orth_n[cell]; i++) {
        int t = orth[cell][i], k = s->kind[t];
        if (k == LETTUCE && !s->exempt[t]) v += s->owner[t] != p ? 1 : -1;
        if (k != EMPTY && k != POND && s->owner[t] == 1 - p) crowd++;
    }
    return v * 10 + crowd;
}

static void end_season(State *s, int first) {
    for (int turn = 0; turn < 2; turn++) {
        int p = turn == 0 ? first : 1 - first, mints[N], n = 0;
        for (int c = 0; c < N; c++)
            if (s->kind[c] == MINT && s->owner[c] == p) mints[n++] = c;
        for (int m = 0; m < n; m++) {
            int best = -1, best_value = 0;
            for (int i = 0; i < orth_n[mints[m]]; i++) {
                int t = orth[mints[m]][i];
                if (s->kind[t] != EMPTY) continue;
                int v = mint_value(s, t, p);
                if (best < 0 || v > best_value) { best = t; best_value = v; }
            }
            if (best >= 0) {
                s->kind[best] = MINT;
                s->owner[best] = (int8_t)p;
                s->compost[best] = 0;
                s->exempt[best] = 0;
            }
        }
    }
    uint8_t shade[N] = {0}, later[N] = {0}, dying[N] = {0}, dead[N] = {0};
    for (int c = 0; c < N; c++)
        if (s->kind[c] == SUNFLOWER)
            for (int i = 0; i < orth_n[c]; i++) shade[orth[c][i]] = 1;
    for (int c = 0; c < N; c++)
        if (s->kind[c] == SUNFLOWER && !s->exempt[c] && shade[c]) dying[c] = dead[c] = 1;
    for (int c = 0; c < N; c++)
        if (s->kind[c] == SUNFLOWER && !dying[c])
            for (int i = 0; i < orth_n[c]; i++) later[orth[c][i]] = 1;
    for (int c = 0; c < N; c++) {
        int k = s->kind[c];
        if (k < ROSE || k > LETTUCE || s->exempt[c]) continue;
        if (k == FERN) {
            dead[c] = !later[c];
        } else if (k == LETTUCE) {
            for (int i = 0; i < orth_n[c]; i++)
                if (s->kind[orth[c][i]] == MINT) dead[c] = 1;
        } else if (later[c]) {
            dead[c] = 1;
        } else {
            dead[c] = 1;
            for (int i = 0; i < reach_n[c]; i++)
                if (s->kind[reach[c][i]] == HIVE) { dead[c] = 0; break; }
        }
    }
    for (int c = 0; c < N; c++) {
        int k = s->kind[c];
        if (k == EMPTY || k == POND) continue;
        if (dead[c]) {
            s->kind[c] = EMPTY;
            s->owner[c] = -1;
            s->compost[c] = 1;
            s->exempt[c] = 0;
            continue;
        }
        s->exempt[c] = 0;
        s->score[s->owner[c]] += POINTS[k];
    }
}

static void put(State *s, int p, int plant, int c) {
    s->stock[p][plant - 1]--;
    s->kind[c] = (uint8_t)plant;
    s->owner[c] = (int8_t)p;
    s->exempt[c] = s->compost[c];
    s->compost[c] = 0;
}

static int margin_if_ended(const State *s, int p, int first) {
    State t = *s;
    end_season(&t, first);
    return t.score[p] - t.score[1 - p];
}

/* A casual player: usually one of the five best-looking plantings, sometimes anything. */
static int casual_move(State *s, int p, int first) {
    int plants[6 * N], cells[6 * N], values[6 * N], n = 0;
    for (int i = 0; i < 6; i++) {
        if (!s->stock[p][i]) continue;
        for (int c = 0; c < N; c++) {
            if (s->kind[c] != EMPTY) continue;
            State t = *s;
            put(&t, p, i + 1, c);
            plants[n] = i + 1;
            cells[n] = c;
            values[n] = margin_if_ended(&t, p, first) * 1000 + (int)rnd(500);
            n++;
        }
    }
    if (!n) return 0;
    int pick = 0;
    if (rnd(5) == 0) {
        pick = (int)rnd(n);
    } else {
        static const int WEIGHT[5] = {6, 4, 3, 2, 1};
        int top[5], m = n < 5 ? n : 5, total = 0;
        for (int r = 0; r < m; r++) {
            int best = -1;
            for (int j = 0; j < n; j++) {
                int used = 0;
                for (int q = 0; q < r; q++) used |= top[q] == j;
                if (!used && (best < 0 || values[j] > values[best])) best = j;
            }
            top[r] = best;
            total += WEIGHT[r];
        }
        int roll = (int)rnd(total);
        for (int r = 0; r < m; r++) {
            roll -= WEIGHT[r];
            if (roll < 0) { pick = top[r]; break; }
        }
    }
    put(s, p, plants[pick], cells[pick]);
    return 1;
}

/* Three casual seasons, then the neighbour plants its winter seeds. You are player 0. */
static void winter_position(State *out) {
    State s;
    memset(&s, 0, sizeof s);
    memset(s.owner, -1, sizeof s.owner);
    s.kind[POND_CELL] = POND;
    for (int p = 0; p < 2; p++) memcpy(s.stock[p], STOCK, sizeof STOCK);
    s.score[0] = 1;
    /* Each gardener keeps three random seeds back for winter, so the puzzles differ in what
     * you hold: casual players would otherwise always have spent the same plants. */
    int kept[2][6] = {{0}};
    for (int p = 0; p < 2; p++)
        for (int i = 0; i < 3; i++) {
            int plant;
            do plant = (int)rnd(6); while (!s.stock[p][plant]);
            s.stock[p][plant]--;
            kept[p][plant]++;
        }
    for (int season = 0; season < 3; season++) {
        const char *order = ORDER[season % 2];
        int first = order[0] == 'A' ? 0 : 1;
        for (int ply = 0; ply < 6; ply++) casual_move(&s, order[ply] == 'A' ? 0 : 1, first);
        end_season(&s, first);
    }
    for (int p = 0; p < 2; p++)
        for (int i = 0; i < 6; i++) s.stock[p][i] += kept[p][i];
    int you = (int)rnd(2);
    for (int i = 0; i < 3; i++) casual_move(&s, 1 - you, you);
    *out = s;
    for (int c = 0; c < N; c++)
        if (you == 1 && out->owner[c] >= 0) out->owner[c] = (int8_t)(1 - out->owner[c]);
    memcpy(out->stock[0], s.stock[you], sizeof STOCK);
    memset(out->stock[1], 0, sizeof STOCK);
    out->score[0] = s.score[you];
    out->score[1] = s.score[1 - you];
}

typedef struct { int cell[3], plant[3], rival; } Winner;

/* Tries every way to plant the three seeds of `hand`. Returns the number of best ways,
 * or MAX_WINNERS + 1 if there are too many. */
static int solve(const State *z, const int hand[3], int *best, Winner *winners) {
    int perms[6][3], n_perm = 0;
    static const int ORDERS[6][3] = {{0,1,2},{0,2,1},{1,0,2},{1,2,0},{2,0,1},{2,1,0}};
    for (int i = 0; i < 6; i++) {
        int a = hand[ORDERS[i][0]], b = hand[ORDERS[i][1]], c = hand[ORDERS[i][2]], seen = 0;
        for (int j = 0; j < n_perm; j++)
            seen |= perms[j][0] == a && perms[j][1] == b && perms[j][2] == c;
        if (!seen) { perms[n_perm][0] = a; perms[n_perm][1] = b; perms[n_perm][2] = c; n_perm++; }
    }
    int free_cells[N], n_free = 0, count = 0;
    for (int c = 0; c < N; c++)
        if (z->kind[c] == EMPTY) free_cells[n_free++] = c;
    *best = -10000;
    for (int i = 0; i < n_free; i++)
        for (int j = i + 1; j < n_free; j++)
            for (int k = j + 1; k < n_free; k++)
                for (int q = 0; q < n_perm; q++) {
                    State t = *z;
                    int cells[3] = {free_cells[i], free_cells[j], free_cells[k]};
                    for (int m = 0; m < 3; m++) put(&t, 0, perms[q][m], cells[m]);
                    end_season(&t, 0);
                    int margin = t.score[0] - t.score[1];
                    if (margin > *best) { *best = margin; count = 0; }
                    if (margin == *best && count <= MAX_WINNERS) {
                        if (count < MAX_WINNERS) {
                            memcpy(winners[count].cell, cells, sizeof cells);
                            memcpy(winners[count].plant, perms[q], sizeof cells);
                            winners[count].rival = t.score[1];
                        }
                        count++;
                    }
                }
    return count;
}

/* True if taking a best-looking planting three times in a row can reach the target. */
static int one_at_a_time(const State *s, int left, int target) {
    if (!left) return margin_if_ended(s, 0, 0) >= target;
    int top = -10000, n = 0;
    State next[TIE_WIDTH];
    for (int i = 0; i < 6; i++) {
        if (!s->stock[0][i]) continue;
        for (int c = 0; c < N; c++) {
            if (s->kind[c] != EMPTY) continue;
            State t = *s;
            put(&t, 0, i + 1, c);
            int v = margin_if_ended(&t, 0, 0);
            if (v > top) { top = v; n = 0; }
            if (v == top) {
                /* Keep a spread sample of the ties, not the first few in board order. */
                if (n < TIE_WIDTH) next[n] = t;
                else if (rnd(n + 1) < TIE_WIDTH) next[rnd(TIE_WIDTH)] = t;
                n++;
            }
        }
    }
    for (int i = 0; i < n && i < TIE_WIDTH; i++)
        if (one_at_a_time(&next[i], left - 1, target)) return 1;
    return 0;
}

/* Looks for one puzzle in the game of this seed. Prints it and returns 1 if there is one. */
static int try_seed(uint64_t seed) {
    rng_state = seed * 0x9E3779B97F4A7C15ULL + 1;
    for (int i = 0; i < 8; i++) rnd(2);
    State z;
    winter_position(&z);
    int n_free = 0;
    for (int c = 0; c < N; c++) n_free += z.kind[c] == EMPTY;
    if (n_free < MIN_FREE || n_free > MAX_FREE) return 0;

    int hands[64][3], n_hands = 0;
    for (int a = 0; a < 6; a++)
        for (int b = a; b < 6; b++)
            for (int c = b; c < 6; c++) {
                int need[6] = {0};
                need[a]++; need[b]++; need[c]++;
                int ok = !(a == b && b == c); /* three of a kind is not offered */
                for (int i = 0; i < 6; i++) ok &= need[i] <= z.stock[0][i];
                if (ok) { hands[n_hands][0] = a + 1; hands[n_hands][1] = b + 1; hands[n_hands][2] = c + 1; n_hands++; }
            }
    State idle = z;
    end_season(&idle, 0);
    int idle_margin = idle.score[0] - idle.score[1];

    for (int tries = 0; tries < 4 && n_hands > 0; tries++) {
        int h = (int)rnd(n_hands), hand[3];
        memcpy(hand, hands[h], sizeof hand);
        memcpy(hands[h], hands[--n_hands], sizeof hand);
        State p = z;
        memset(p.stock[0], 0, sizeof STOCK);
        for (int i = 0; i < 3; i++) p.stock[0][hand[i] - 1]++;
        Winner winners[MAX_WINNERS];
        int best, count = solve(&p, hand, &best, winners);
        if (count > MAX_WINNERS || best - idle_margin < MIN_GAIN) continue;
        int costs = 1;
        for (int i = 0; i < count; i++) costs &= winners[i].rival < idle.score[1];
        if (!costs || one_at_a_time(&p, 3, best)) continue;

        /* The best result wins by exactly one point. */
        int mine = p.score[0], theirs = p.score[1] + best - 1;
        if (theirs < 0) { mine -= theirs; theirs = 0; }
        for (int c = 0; c < N; c++) {
            int k = p.kind[c];
            char ch = LETTER[k];
            if (k == EMPTY && p.compost[c]) ch = '*';
            else if (k != EMPTY && k != POND && p.owner[c] == 1) ch = (char)(ch + 32);
            putchar(ch);
        }
        putchar('|');
        for (int c = 0, first = 1; c < N; c++)
            if (p.exempt[c]) { printf(first ? "%d" : ",%d", c); first = 0; }
        putchar('|');
        for (int i = 0; i < 6; i++) printf("%d", p.stock[0][i]);
        printf("|%d,%d|", mine, theirs);
        for (int i = 0; i < 3; i++)
            printf(i ? ",%d" : "%d", (winners[0].plant[i] - 1) * N + winners[0].cell[i]);
        printf("|%d\n", count);
        return 1;
    }
    return 0;
}

int main(int argc, char **argv) {
    uint64_t first = argc > 1 ? strtoull(argv[1], 0, 10) : 0;
    uint64_t step = argc > 2 ? strtoull(argv[2], 0, 10) : 1;
    int wanted = argc > 3 ? atoi(argv[3]) : 1;
    uint64_t limit = argc > 4 ? strtoull(argv[4], 0, 10) : 10000000;
    build_tables();
    for (uint64_t seed = first, tried = 0; wanted > 0 && tried < limit; seed += step, tried++)
        if (try_seed(seed)) {
            wanted--;
            fflush(stdout);
        }
    return 0;
}
