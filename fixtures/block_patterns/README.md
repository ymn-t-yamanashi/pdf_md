# Block Pattern Fixtures

All fixture PDFs use English text and shaded block backgrounds so block boundaries are visually obvious.

- `pattern_01_basic_two_column.pdf`: basic two-column, two-block layout
- `pattern_02_two_rows.pdf`: two rows of two-column blocks
- `pattern_03_long_wrap.pdf`: longer block text that wraps within each column
- `pattern_04_staggered_height.pdf`: left and right blocks start at different heights
- `pattern_05_three_column.pdf`: three columns on one row
- `pattern_06_center_gap_small.pdf`: narrow gap between two columns
- `pattern_07_mixed_single_and_multi.pdf`: single-column intro followed by shaded two-column blocks
- `pattern_08_right_only_tail.pdf`: right-side block has an extra trailing line
- `pattern_09_magazine_feature.pdf`: large heading with mixed small and large editorial blocks
- `pattern_10_overlapping_cards.pdf`: partially overlapping cards
- `pattern_11_magazine_grid.pdf`: travel-magazine style mixed grid with side tips
- `pattern_12_mixed_font_sizes.pdf`: blocks with visibly different font sizes
- `pattern_13_dense_grid.pdf`: dense six-card grid
- `pattern_14_editorial_columns.pdf`: intro paragraph followed by a three-column editorial grid
- `pattern_15_basic_table.pdf`: simple three-column table
- `pattern_16_table_with_heading.pdf`: heading followed by a three-column table

Goal:
- verify each block is read as one sentence
- verify separate blocks are not merged together
- verify narrow gaps and uneven heights still split correctly
- verify English words remain searchable as words
- verify table regions are emitted as Markdown tables
