// Finds what looks clickable. Reads a screenshot (PPM, from grim) on stdin and prints one
// "x y width height" line per thing, biggest first. Usage: detect [screen scale]
#include <ctype.h>
#include <limits.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { int x0, y0, x1, y1, dead; } Box;
typedef struct { int a, b, up; Box box; } Run; // a..b: one stretch of edge pixels in a row

static Run *run;
static int root(int i) {
  while (run[i].up != i) i = run[i].up = run[run[i].up].up;
  return i;
}
static void join(int i, int j) {
  i = root(i), j = root(j);
  if (i == j) return;
  Box *p = &run[i].box, *q = &run[j].box;
  if (q->x0 < p->x0) p->x0 = q->x0;
  if (q->y0 < p->y0) p->y0 = q->y0;
  if (q->x1 > p->x1) p->x1 = q->x1;
  if (q->y1 > p->y1) p->y1 = q->y1;
  run[j].up = i;
}
static int width(const Box *b) { return b->x1 - b->x0 + 1; }
static int height(const Box *b) { return b->y1 - b->y0 + 1; }
static int smaller(const void *p, const void *q) { return width(p) * height(p) - width(q) * height(q); }

int main(int c, char **v) {
  char *end;
  double s = c == 2 ? strtod(v[1], &end) : 1;
  if (c > 2 || (c == 2 && *end) || !isfinite(s) || s <= 0) return 1;
  int w, h, max;
  if (scanf("P6 %d %d %d", &w, &h, &max) != 3 || w < 8 || h < 8 || w > INT_MAX / h || max != 255 || !isspace(getchar())) return 1;
  long n = (long)w * h;
  if ((size_t)n > SIZE_MAX / sizeof(Run)) return 1;
  unsigned char *rgb = malloc(n * 3), *g = malloc(n), *e = calloc(n, 1), *dir = calloc(n, 1), *keep = malloc(n);
  if (!rgb || !g || !e || !dir || !keep) return 1;
  if (fread(rgb, 3, n, stdin) != (size_t)n) return 1;
  for (long i = 0; i < n; i++) g[i] = (rgb[i * 3] * 77 + rgb[i * 3 + 1] * 150 + rgb[i * 3 + 2] * 29) >> 8;

  free(rgb);

  // Edges: a strong contrast starts one, weaker pixels touching it continue it.
  for (int y = 1; y < h - 1; y++)
    for (long i = (long)y * w + 1; i < (long)(y + 1) * w - 1; i++) {
      int gx = g[i - w + 1] + 2 * g[i + 1] + g[i + w + 1] - g[i - w - 1] - 2 * g[i - 1] - g[i + w - 1];
      int gy = g[i + w - 1] + 2 * g[i + w] + g[i + w + 1] - g[i - w - 1] - 2 * g[i - w] - g[i - w + 1];
      int m = abs(gx) + abs(gy);
      e[i] = (m > 40) + (m > 110);
      dir[i] = (abs(gx) * 4 < abs(gy)) | (abs(gy) * 4 < abs(gx)) << 1; // 1 = runs across, 2 = runs down
    }
  free(g);
  int *todo = malloc(n * sizeof *todo), top = 0, near[] = {-w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1};
  if (!todo) return 1;
  for (long i = 0; i < n; i++)
    if (e[i] == 2) todo[top++] = i;
  while (top) {
    int i = todo[--top];
    for (int k = 0; k < 8; k++)
      if (e[i + near[k]] == 1) e[i + near[k]] = 2, todo[top++] = i + near[k];
  }
  free(todo);
  for (long i = 0; i < n; i++) keep[i] = e[i] = e[i] == 2;

  // Borders and separators are long straight lines. Drop them, or they glue everything together.
  for (int y = 0; y < h; y++)
    for (int x = 0, from = 0; x <= w; x++)
      if (x == w || !e[(long)y * w + x] || !(dir[(long)y * w + x] & 1)) {
        if (x - from >= 70 * s) memset(keep + (long)y * w + from, 0, x - from);
        from = x + 1;
      }
  for (int x = 0; x < w; x++)
    for (int y = 0, from = 0; y <= h; y++)
      if (y == h || !e[(long)y * w + x] || !(dir[(long)y * w + x] & 2)) {
        if (y - from >= 45 * s)
          for (int k = from; k < y; k++) keep[(long)k * w + x] = 0;
        from = y + 1;
      }

  free(e);
  free(dir);

  // Join letters into words: fill gaps of a few pixels across and two pixels down.
  for (int y = 0; y < h; y++)
    for (int x = 0, last = -1; x < w; x++)
      if (keep[(long)y * w + x]) {
        if (last >= 0 && x - last > 1 && x - last <= 6 * s) memset(keep + (long)y * w + last, 1, x - last);
        last = x;
      }
  for (long i = w; i < n - 2 * w; i++) keep[i] |= keep[i - w] & (keep[i + w] | keep[i + 2 * w]);

  // Whatever is still connected is one thing.
  run = malloc((n / 2 + 1) * sizeof *run);
  if (!run) return 1;
  int runs = 0;
  for (int y = 0, above = 0; y < h; y++) {
    int first = runs, k = above;
    for (int x = 0; x < w; x++) {
      if (!keep[(long)y * w + x]) continue;
      int a = x;
      while (x + 1 < w && keep[(long)y * w + x + 1]) x++;
      run[runs] = (Run){a, x, runs, {a, y, x, y, 0}};
      while (k < first && run[k].b < a - 1) k++;
      for (int j = k; j < first && run[j].a <= x + 1; j++) join(j, runs);
      runs++;
    }
    above = first;
  }
  free(keep);
  Box *b = malloc((runs + 1) * sizeof *b);
  if (!b) return 1;
  int boxes = 0;
  for (int i = 0; i < runs; i++) {
    int bw = width(&run[i].box), bh = height(&run[i].box);
    // Too thin is a leftover border, except the three dots of a menu button.
    if (run[i].up == i && bh >= 6 * s && bh <= 4 * bw && (bw >= 7 * s || bh >= 13 * s)) b[boxes++] = run[i].box;
  }

  free(run);

  // One target per control. A box around several things is a group: keep the things.
  // Any other box is the control itself: drop what is drawn inside it.
  qsort(b, boxes, sizeof *b, smaller);
  // Index smaller boxes by the row of their center. Zero marks the end of a row's list.
  int *row = calloc(h, sizeof *row), *next = malloc((boxes + 1) * sizeof *next);
  if (!row || !next) return 1;
  for (int i = 0; i < boxes; i++) {
    if (width(&b[i]) < 420 * s && height(&b[i]) < 90 * s) {
      for (int pass = 0, inside = 0; pass < 2; pass++)
        for (int y = b[i].y0; y <= b[i].y1; y++)
          for (int j = row[y]; j; j = next[j]) {
            Box *candidate = &b[j - 1];
            int x = (candidate->x0 + candidate->x1) / 2;
            if (candidate->dead || x < b[i].x0 || x > b[i].x1) continue;
            if (!pass) inside++;
            else if (inside > 1 && width(&b[i]) > 40 * s) b[i].dead = 1;
            else candidate->dead = 1;
          }
    }
    int y = (b[i].y0 + b[i].y1) / 2;
    next[i + 1] = row[y];
    row[y] = i + 1;
  }
  for (int i = boxes; i--;)
    if (!b[i].dead) printf("%d %d %d %d\n", b[i].x0, b[i].y0, width(&b[i]), height(&b[i]));
}
