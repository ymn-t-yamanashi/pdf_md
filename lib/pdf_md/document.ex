defmodule PdfMd.Document do
  @moduledoc false

  alias PdfMd.Block
  alias PdfMd.Ocr
  alias PdfMd.OllamaClient
  alias PdfMd.Page
  alias PdfMd.Pdf

  defstruct [:input_path, :output_path, :processed_at, pages: []]

  def build(input_path, opts \\ []) do
    input_path = Path.expand(input_path)

    with :ok <- validate_input(input_path),
         {:ok, page_texts} <- Pdf.extract_pages(input_path, opts),
         {:ok, page_layouts} <- Pdf.extract_page_layouts(input_path),
         {:ok, figure_texts} <- Ocr.extract_figure_texts(input_path, opts) do
      pages =
        page_texts
        |> Enum.with_index(1)
        |> Enum.map(fn {page_text, page_number} ->
          page_layout = Enum.at(page_layouts, page_number - 1, %{blocks: []})

          build_page(
            page_text,
            page_layout,
            page_number,
            Map.get(figure_texts, page_number, [])
          )
        end)

      {:ok,
       %__MODULE__{
         input_path: input_path,
         output_path: output_path(input_path),
         processed_at: DateTime.utc_now() |> DateTime.truncate(:second),
         pages: pages
       }}
    end
  end

  def output_path(%__MODULE__{output_path: output_path}), do: output_path
  def output_path(input_path) when is_binary(input_path), do: Path.rootname(input_path) <> ".md"

  if Mix.env() == :test do
    def build_page_for_test(page_text, page_number, figure_texts) do
      {:ok, build_page(page_text, %{blocks: []}, page_number, figure_texts)}
    end

    def build_page_for_test_with_layout(page_text, page_layout, page_number, figure_texts) do
      build_page(page_text, page_layout, page_number, figure_texts)
    end
  end

  def to_markdown(%__MODULE__{} = document) do
    front_matter = """
    ---
    source_file: #{Path.basename(document.input_path)}
    processed_at: #{DateTime.to_iso8601(document.processed_at)}
    page_count: #{length(document.pages)}
    ---
    """

    body =
      document.pages
      |> Enum.map(&page_to_markdown(&1, document))
      |> Enum.join("\n\n---\n\n")

    String.trim(front_matter <> "\n\n" <> body) <> "\n"
  end

  defp page_to_markdown(%Page{} = page, document) do
    content =
      page.blocks
      |> Enum.map(&block_to_markdown/1)
      |> Enum.reject(&(&1 == ""))
      |> Enum.join("\n\n")

    figure_section =
      case page.figure_texts do
        [] ->
          nil

        figure_texts ->
          figure_lines =
            figure_texts
            |> Enum.map_join("\n", fn %Block{text: text, evidence_id: evidence_id} ->
              _ = evidence_id
              "- " <> String.replace(text, "\n", " ")
            end)

          "### Figure Text\n\n" <> figure_lines
      end

    llm_input =
      [content, figure_section]
      |> Enum.reject(&is_nil/1)
      |> Enum.join("\n\n")

    formatted_content =
      case OllamaClient.format_page(page, llm_input, document, []) do
        {:ok, formatted} -> formatted
        {:error, _reason} -> llm_input
      end

    [
      "## Page #{page.number}",
      "<!-- layout: #{page.layout} -->",
      String.trim(formatted_content)
    ]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n\n")
  end

  defp block_to_markdown(%Block{type: :heading, text: text, evidence_id: evidence_id}) do
    _ = evidence_id
    "### " <> inline_text(text)
  end

  defp block_to_markdown(%Block{type: :list_item, text: text, evidence_id: evidence_id}) do
    _ = evidence_id
    "- " <> inline_text(text)
  end

  defp block_to_markdown(%Block{type: :table, text: text, evidence_id: evidence_id}) do
    _ = evidence_id
    text
  end

  defp block_to_markdown(%Block{text: text, evidence_id: evidence_id}) do
    _ = evidence_id
    inline_text(text)
  end

  defp build_page(page_text, page_layout, page_number, figure_texts) do
    layout = infer_layout(page_text)

    blocks =
      page_layout
      |> blocks_from_layout(page_text, layout)
      |> expand_blocks()
      |> Enum.with_index(1)
      |> Enum.map(fn {block_text, index} ->
        case block_text do
          %{type: type, text: text} ->
            %Block{
              type: type,
              text: text,
              evidence_id: evidence_id(page_number, index)
            }

          text when is_binary(text) ->
            %Block{
              type: infer_block_type(text),
              text: normalize_text(text),
              evidence_id: evidence_id(page_number, index)
            }
        end
      end)

    figure_blocks =
      figure_texts
      |> Enum.with_index(1)
      |> Enum.map(fn {text, index} ->
        %Block{
          type: :figure_text,
          text: text,
          evidence_id: evidence_id(page_number, length(blocks) + index)
        }
      end)

    %Page{
      number: page_number,
      layout: infer_layout_from_blocks(page_layout.blocks, layout),
      blocks: blocks,
      figure_texts: figure_blocks
    }
  end

  defp blocks_from_layout(%{blocks: []}, page_text, layout) do
    page_text
    |> reorder_text(layout)
    |> String.split(~r/\n\s*\n/u, trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp blocks_from_layout(%{blocks: blocks}, _page_text, _layout) do
    blocks
    |> group_layout_blocks()
    |> Enum.reject(fn
      %{text: ""} -> true
      "" -> true
      _ -> false
    end)
  end

  defp group_layout_blocks(blocks) do
    rows = build_block_rows(blocks)

    rows
    |> Enum.reduce({[], []}, fn row, {acc, table_rows} ->
      if table_row_candidate?(row) do
        {acc, [row | table_rows]}
      else
        {flush_table_rows(acc, table_rows) ++ Enum.map(row, &layout_block_to_source/1), []}
      end
    end)
    |> then(fn {acc, table_rows} -> flush_table_rows(acc, table_rows) end)
  end

  defp build_block_rows(blocks) do
    blocks
    |> Enum.reduce([], fn block, rows ->
      case Enum.find_index(rows, fn row -> row_matches_layout?(row, block) end) do
        nil ->
          [[block] | rows]

        index ->
          List.update_at(rows, index, fn row -> [block | row] end)
      end
    end)
    |> Enum.map(fn row -> Enum.sort_by(row, & &1.x_min) end)
    |> Enum.sort_by(&row_y/1)
  end

  defp flush_table_rows(acc, []), do: acc

  defp flush_table_rows(acc, table_rows) do
    rows = Enum.reverse(table_rows)

    if table_candidate?(rows) do
      acc ++
        [
          %{
            type: :table,
            text:
              rows_to_markdown_table(
                Enum.map(rows, &Enum.map(&1, fn block -> inline_text(block.text) end))
              )
          }
        ]
    else
      acc ++ Enum.flat_map(rows, fn row -> Enum.map(row, &layout_block_to_source/1) end)
    end
  end

  defp table_candidate?(rows) do
    length(rows) >= 2 and
      rows |> hd() |> length() >= 2 and
      Enum.all?(rows, &(length(&1) == length(hd(rows)))) and
      aligned_columns?(rows) and
      Enum.all?(List.flatten(rows), &single_line_block?/1)
  end

  defp table_row_candidate?(row) do
    length(row) >= 2 and Enum.all?(row, &single_line_block?/1)
  end

  defp aligned_columns?(rows) do
    anchor_row = hd(rows)

    Enum.all?(rows, fn row ->
      Enum.zip(anchor_row, row)
      |> Enum.all?(fn {left, right} -> abs(left.x_min - right.x_min) <= 20.0 end)
    end)
  end

  defp single_line_block?(block), do: not String.contains?(block.text, "\n")

  defp row_y(row) do
    row
    |> Enum.map(& &1.y_min)
    |> Enum.min()
  end

  defp row_matches_layout?(row, block) do
    row_min = Enum.min(Enum.map(row, & &1.y_min))
    row_max = Enum.max(Enum.map(row, &Map.get(&1, :y_max, &1.y_min)))
    block_max = Map.get(block, :y_max, block.y_min)
    overlap = min(row_max, block_max) - max(row_min, block.y_min)

    overlap >= -6.0 or abs(block.y_min - row_min) <= 18.0
  end

  defp layout_block_to_source(%{lines: lines} = block) do
    case table_from_lines(lines) do
      {:ok, table_markdown} -> %{type: :table, text: table_markdown}
      :error -> String.trim(block.text)
    end
  end

  defp layout_block_to_source(block), do: String.trim(block.text)

  defp infer_layout_from_blocks(blocks, fallback) when blocks == [], do: fallback

  defp infer_layout_from_blocks(blocks, _fallback) do
    xs =
      blocks
      |> Enum.map(& &1.x_min)
      |> Enum.sort()
      |> Enum.reduce([], fn x, acc ->
        case acc do
          [] ->
            [x]

          [last | _] = values when abs(x - last) < 40.0 ->
            values

          values ->
            [x | values]
        end
      end)

    if length(xs) >= 2 do
      "multi-column"
    else
      "single-column"
    end
  end

  defp infer_block_type(text) do
    cond do
      String.starts_with?(text, ["- ", "* ", "• "]) -> :list_item
      String.contains?(text, "|") and String.contains?(text, "\n") -> :table
      heading?(text) -> :heading
      true -> :paragraph
    end
  end

  defp expand_blocks(paragraphs) do
    Enum.flat_map(paragraphs, fn paragraph ->
      if is_map(paragraph) do
        [paragraph]
      else
        lines =
          paragraph
          |> String.split("\n")
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))

        if Enum.all?(lines, &list_line?/1) do
          lines
        else
          [Enum.join(lines, "\n")]
        end
      end
    end)
  end

  defp list_line?(line), do: String.starts_with?(line, ["- ", "* ", "• "])

  defp table_from_lines(lines) do
    rows =
      lines
      |> Enum.map(&line_to_cells/1)
      |> Enum.reject(&(&1 == []))

    with true <- length(rows) >= 2,
         column_count when column_count >= 2 <- rows |> hd() |> length(),
         true <- Enum.all?(rows, &(length(&1) == column_count)),
         true <- Enum.all?(rows, &plausible_table_row?/1) do
      {:ok, rows_to_markdown_table(rows)}
    else
      _ -> :error
    end
  end

  defp line_to_cells(%{words: words}) do
    words
    |> Enum.sort_by(& &1.x_min)
    |> Enum.reduce([], fn word, acc ->
      case acc do
        [] ->
          [%{text: word.text, x_max: word.x_max}]

        [%{text: text, x_max: x_max} | rest] ->
          if word.x_min - x_max >= 18.0 do
            [%{text: word.text, x_max: word.x_max}, %{text: text, x_max: x_max} | rest]
          else
            [%{text: text <> " " <> word.text, x_max: word.x_max} | rest]
          end
      end
    end)
    |> Enum.reverse()
    |> Enum.map(&String.trim(&1.text))
  end

  defp plausible_table_row?(cells) do
    Enum.all?(cells, fn cell ->
      cell != "" and String.length(cell) <= 40
    end)
  end

  defp rows_to_markdown_table([header | rows]) do
    separator = Enum.map_join(header, " | ", fn _ -> "---" end)

    [
      "| " <> Enum.join(header, " | ") <> " |",
      "| " <> separator <> " |"
      | Enum.map(rows, fn row -> "| " <> Enum.join(row, " | ") <> " |" end)
    ]
    |> Enum.join("\n")
  end

  defp heading?(text) do
    not String.contains?(text, "\n") and String.length(text) < 80 and
      String.match?(text, ~r/^[^\.\。]+$/u)
  end

  defp normalize_text(text) do
    text
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n")
  end

  defp inline_text(text) do
    text
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> join_fragments()
  end

  defp join_fragments([]), do: ""
  defp join_fragments([fragment]), do: fragment

  defp join_fragments([first | rest]) do
    Enum.reduce(rest, first, fn fragment, acc ->
      acc <> join_separator(acc, fragment) <> fragment
    end)
  end

  defp join_separator(left, right) do
    left_char = String.last(left)
    right_char = String.first(right)

    cond do
      is_nil(left_char) or is_nil(right_char) -> ""
      cjk_boundary?(left_char, right_char) -> ""
      word_boundary?(left_char, right_char) -> " "
      punctuation_boundary?(left_char, right_char) -> " "
      true -> ""
    end
  end

  defp cjk_boundary?(left, right) do
    String.match?(left, ~r/\p{Han}|\p{Hiragana}|\p{Katakana}/u) or
      String.match?(right, ~r/\p{Han}|\p{Hiragana}|\p{Katakana}/u)
  end

  defp word_boundary?(left, right) do
    String.match?(left, ~r/[A-Za-z0-9]/u) and String.match?(right, ~r/[A-Za-z0-9]/u)
  end

  defp punctuation_boundary?(left, right) do
    String.match?(left, ~r/[.!?:;]/u) and String.match?(right, ~r/[A-Z0-9]/u)
  end

  defp infer_layout(page_text) do
    lines =
      page_text
      |> String.split("\n")
      |> Enum.map(&String.trim_trailing/1)
      |> Enum.reject(&(&1 == ""))

    multi_column_lines =
      Enum.count(lines, fn line ->
        String.match?(line, ~r/\S\s{3,}\S/u)
      end)

    if multi_column_lines >= max(2, div(length(lines), 8)) do
      "multi-column"
    else
      "single-column"
    end
  end

  defp reorder_text(page_text, "single-column"), do: page_text

  defp reorder_text(page_text, "multi-column") do
    page_text
    |> String.split(~r/\n\s*\n/u, trim: true)
    |> Enum.flat_map(&reorder_group/1)
    |> Enum.join("\n\n")
  end

  defp reorder_group(group_text) do
    {rows, column_count} =
      group_text
      |> String.split("\n")
      |> Enum.reduce({[], 1}, fn line, {rows_acc, prev_count} ->
        row = split_multi_columns(line, prev_count)
        next_count = max(prev_count, max(length(row), 1))
        {[row | rows_acc], next_count}
      end)

    rows = Enum.reverse(rows)

    0..(column_count - 1)
    |> Enum.map(fn index ->
      rows
      |> Enum.map(&Enum.at(&1, index))
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&String.trim_trailing/1)
      |> Enum.reject(&(&1 == ""))
    end)
    |> Enum.reject(&(&1 == []))
    |> Enum.map(&Enum.join(&1, "\n"))
  end

  defp split_multi_columns(line, prev_count) do
    parts =
      Regex.split(~r/\s{3,}/u, line, trim: false)
      |> Enum.map(&String.trim/1)

    non_blank_parts = Enum.reject(parts, &(&1 == ""))

    cond do
      non_blank_parts == [] ->
        []

      length(non_blank_parts) == 1 and String.match?(line, ~r/^\s{3,}\S/u) and prev_count > 1 ->
        List.duplicate(nil, prev_count - 1) ++ non_blank_parts

      true ->
        parts
        |> trim_blank_edges()
        |> Enum.map(&blank_to_nil/1)
    end
  end

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value), do: value

  defp trim_blank_edges(items) do
    items
    |> Enum.drop_while(&(&1 == ""))
    |> Enum.reverse()
    |> Enum.drop_while(&(&1 == ""))
    |> Enum.reverse()
  end

  defp evidence_id(page_number, index) do
    "p#{page_number}-b" <> String.pad_leading(Integer.to_string(index), 2, "0")
  end

  defp validate_input(input_path) do
    cond do
      not File.exists?(input_path) -> {:error, :enoent}
      Path.extname(input_path) |> String.downcase() != ".pdf" -> {:error, :not_pdf}
      true -> :ok
    end
  end
end
