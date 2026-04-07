#!/usr/bin/env bash
set -euo pipefail

outdir="$(cd "$(dirname "$0")" && pwd)"
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

write_common_prolog() {
  cat <<'EOF'
%!PS-Adobe-3.0
%%Pages: 1
%%BoundingBox: 0 0 612 792
/HeaderFont /Helvetica-Bold findfont 16 scalefont def
/BodyFont /Helvetica findfont 12 scalefont def
/SmallFont /Helvetica findfont 9 scalefont def
/LargeFont /Helvetica-Bold findfont 20 scalefont def
/draw_block {
  /line3 exch def
  /line2 exch def
  /line1 exch def
  /h exch def
  /w exch def
  /y exch def
  /x exch def
  gsave
    0.92 setgray
    newpath
    x y moveto
    w 0 rlineto
    0 h neg rlineto
    w neg 0 rlineto
    closepath
    fill
  grestore
  0 setgray
  BodyFont setfont
  x 12 add y 22 sub moveto line1 show
  x 12 add y 40 sub moveto line2 show
  line3 length 0 gt {
    x 12 add y 58 sub moveto line3 show
  } if
} def
/draw_block_small {
  /line3 exch def
  /line2 exch def
  /line1 exch def
  /h exch def
  /w exch def
  /y exch def
  /x exch def
  gsave
    0.88 setgray
    newpath
    x y moveto
    w 0 rlineto
    0 h neg rlineto
    w neg 0 rlineto
    closepath
    fill
  grestore
  0 setgray
  SmallFont setfont
  x 10 add y 18 sub moveto line1 show
  x 10 add y 31 sub moveto line2 show
  line3 length 0 gt {
    x 10 add y 44 sub moveto line3 show
  } if
} def
EOF
}

make_pdf() {
  local name="$1"
  local ps="$tmpdir/$name.ps"
  cat >"$ps"
  ps2pdf "$ps" "$outdir/$name.pdf"
}

{
write_common_prolog
cat <<'EOF'
72 740 190 62 (First sample block) (data line) () draw_block
330 740 190 62 (Second sample block) (data line) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_01_basic_two_column

{
write_common_prolog
cat <<'EOF'
72 740 190 62 (First sample block) (data line) () draw_block
330 740 190 62 (Second sample block) (data line) () draw_block
72 620 190 62 (Third sample block) (data line) () draw_block
330 620 190 80 (Fourth sample block) (continued sample) (data line) draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_02_two_rows

{
write_common_prolog
cat <<'EOF'
72 740 220 80 (First long sample) (block data keeps) (reading order) draw_block
320 740 220 80 (Second long sample) (block data keeps) (reading order) draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_03_long_wrap

{
write_common_prolog
cat <<'EOF'
72 728 190 62 (First sample block) (data line) () draw_block
330 752 190 62 (Second sample block) (data line) () draw_block
72 612 190 62 (Third sample block) (data line) () draw_block
330 636 190 62 (Fourth sample block) (data line) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_04_staggered_height

{
write_common_prolog
cat <<'EOF'
40 740 155 62 (First block) (data line) () draw_block
225 740 155 62 (Second block) (data line) () draw_block
410 740 155 62 (Third block) (data line) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_05_three_column

{
write_common_prolog
cat <<'EOF'
92 740 180 62 (First sample block) (data line) () draw_block
286 740 180 62 (Second sample block) (data line) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_06_center_gap_small

{
write_common_prolog
cat <<'EOF'
HeaderFont setfont
72 760 moveto (Page title) show
BodyFont setfont
72 730 moveto (This opening paragraph uses a single-column layout.) show
72 712 moveto (The two shaded blocks below should still be read separately.) show
72 640 190 62 (First sample block) (data line) () draw_block
330 640 190 62 (Second sample block) (data line) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_07_mixed_single_and_multi

{
write_common_prolog
cat <<'EOF'
72 740 190 62 (First sample block) (data line) () draw_block
330 740 190 80 (Second sample block) (extended sample) (data line) draw_block
72 620 190 62 (Third sample block) (data line) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_08_right_only_tail

{
write_common_prolog
cat <<'EOF'
LargeFont setfont
72 768 moveto (Feature opener) show
BodyFont setfont
72 742 moveto (A magazine spread often mixes larger headlines with smaller body blocks.) show
72 680 205 82 (Editorial note) (body copy starts) (with emphasis) draw_block
320 690 205 62 (Sidebar item) (supporting text) () draw_block_small
320 610 205 82 (Interview quote) (continues below) (with context) draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_09_magazine_feature

{
write_common_prolog
cat <<'EOF'
72 748 210 62 (Primary card) (top layer text) () draw_block
112 720 210 62 (Secondary card) (overlap layout) () draw_block
330 748 170 80 (Side card) (smaller aside) (copy block) draw_block_small
showpage
%%EOF
EOF
} | make_pdf pattern_10_overlapping_cards

{
write_common_prolog
cat <<'EOF'
HeaderFont setfont
200 768 moveto (Travel Magazine) show
BodyFont setfont
72 730 160 62 (City guide) (walking route) () draw_block
250 730 110 50 (Tip box) (take water) () draw_block_small
380 730 150 62 (Food stop) (local cafe) () draw_block
72 640 160 62 (Museum stop) (open daily) () draw_block
250 640 110 50 (Note box) (buy ticket) () draw_block_small
380 640 150 62 (River walk) (sunset view) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_11_magazine_grid

{
write_common_prolog
cat <<'EOF'
72 748 210 94 (Cover story) (this block uses) (larger top area) draw_block
330 748 180 50 (Caption block) (small text) () draw_block_small
330 674 180 94 (Analysis box) (multi size text) (still one block) draw_block
72 620 210 50 (Footer note) (small summary) () draw_block_small
showpage
%%EOF
EOF
} | make_pdf pattern_12_mixed_font_sizes

{
write_common_prolog
cat <<'EOF'
72 748 145 62 (Column one) (entry text) () draw_block
233 748 145 62 (Column two) (entry text) () draw_block
394 748 145 62 (Column three) (entry text) () draw_block
72 650 145 62 (Column four) (entry text) () draw_block
233 650 145 62 (Column five) (entry text) () draw_block
394 650 145 62 (Column six) (entry text) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_13_dense_grid

{
write_common_prolog
cat <<'EOF'
HeaderFont setfont
72 770 moveto (Weekend Notes) show
BodyFont setfont
72 744 moveto (Intro paragraph sits above a three-column card layout.) show
72 700 145 62 (Morning plan) (market visit) () draw_block
233 700 145 62 (Lunch plan) (street food) () draw_block
394 700 145 62 (Evening plan) (music hall) () draw_block
72 602 145 62 (Late note) (quiet cafe) () draw_block
233 602 145 62 (Photo stop) (river bridge) () draw_block
394 602 145 62 (Night walk) (old town) () draw_block
showpage
%%EOF
EOF
} | make_pdf pattern_14_editorial_columns

{
write_common_prolog
cat <<'EOF'
/draw_table_cell {
  /label exch def
  /h exch def
  /w exch def
  /y exch def
  /x exch def
  gsave
    0.95 setgray
    newpath
    x y moveto
    w 0 rlineto
    0 h neg rlineto
    w neg 0 rlineto
    closepath
    fill
  grestore
  0 setgray
  newpath
  x y moveto
  w 0 rlineto
  0 h neg rlineto
  w neg 0 rlineto
  closepath
  stroke
  BodyFont setfont
  x 8 add y 18 sub moveto label show
} def
72 740 130 30 (Item) draw_table_cell
202 740 100 30 (Count) draw_table_cell
302 740 120 30 (State) draw_table_cell
72 710 130 30 (Alpha) draw_table_cell
202 710 100 30 (10) draw_table_cell
302 710 120 30 (Ready) draw_table_cell
72 680 130 30 (Beta) draw_table_cell
202 680 100 30 (20) draw_table_cell
302 680 120 30 (Hold) draw_table_cell
showpage
%%EOF
EOF
} | make_pdf pattern_15_basic_table

{
write_common_prolog
cat <<'EOF'
HeaderFont setfont
72 770 moveto (Sales Summary) show
/draw_table_cell {
  /label exch def
  /h exch def
  /w exch def
  /y exch def
  /x exch def
  gsave
    0.93 setgray
    newpath
    x y moveto
    w 0 rlineto
    0 h neg rlineto
    w neg 0 rlineto
    closepath
    fill
  grestore
  0 setgray
  newpath
  x y moveto
  w 0 rlineto
  0 h neg rlineto
  w neg 0 rlineto
  closepath
  stroke
  BodyFont setfont
  x 8 add y 18 sub moveto label show
} def
72 724 120 28 (Month) draw_table_cell
192 724 120 28 (Units) draw_table_cell
312 724 120 28 (Trend) draw_table_cell
72 696 120 28 (Jan) draw_table_cell
192 696 120 28 (120) draw_table_cell
312 696 120 28 (Up) draw_table_cell
72 668 120 28 (Feb) draw_table_cell
192 668 120 28 (118) draw_table_cell
312 668 120 28 (Flat) draw_table_cell
72 640 120 28 (Mar) draw_table_cell
192 640 120 28 (132) draw_table_cell
312 640 120 28 (Up) draw_table_cell
showpage
%%EOF
EOF
} | make_pdf pattern_16_table_with_heading
