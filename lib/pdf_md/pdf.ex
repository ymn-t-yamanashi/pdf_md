defmodule PdfMd.Pdf do
  @moduledoc false

  alias PdfMd.Shell

  def extract_pages(input_path, _opts \\ []) do
    with :ok <- ensure_tool("pdftotext"),
         {:ok, output} <- Shell.run("pdftotext", ["-layout", "-enc", "UTF-8", input_path, "-"]) do
      pages =
        output
        |> String.split("\f")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))

      {:ok, pages}
    end
  end

  def extract_page_layouts(input_path) do
    with :ok <- ensure_tool("pdftotext"),
         {:ok, output} <- Shell.run("pdftotext", ["-bbox-layout", input_path, "-"]) do
      {:ok, parse_bbox_layout(output)}
    end
  end

  def ensure_tool(tool) do
    case System.find_executable(tool) do
      nil -> {:error, {:missing_tool, tool}}
      _path -> :ok
    end
  end

  defp parse_bbox_layout(output) do
    Regex.scan(~r/<page\b[^>]*?>(.*?)<\/page>/us, output, capture: :all_but_first)
    |> Enum.map(fn [page_html] ->
      blocks =
        Regex.scan(~r/<block\b([^>]*)>(.*?)<\/block>/us, page_html, capture: :all_but_first)
        |> Enum.map(fn [attrs, block_html] ->
          %{
            x_min: parse_attr(attrs, "xMin"),
            y_min: parse_attr(attrs, "yMin"),
            x_max: parse_attr(attrs, "xMax"),
            y_max: parse_attr(attrs, "yMax"),
            lines: extract_block_lines(block_html)
          }
        end)
        |> Enum.flat_map(&split_block_by_indent/1)
        |> Enum.reject(&(&1.text == ""))

      %{blocks: sort_blocks(blocks)}
    end)
  end

  defp sort_blocks(blocks) do
    blocks
    |> Enum.sort_by(fn block -> {Float.round(block.y_min, 1), Float.round(block.x_min, 1)} end)
    |> build_rows()
    |> Enum.sort_by(&row_y/1)
    |> Enum.flat_map(fn row ->
      Enum.sort_by(row, & &1.x_min)
    end)
  end

  defp build_rows(blocks) do
    Enum.reduce(blocks, [], fn block, rows ->
      case find_row_index(rows, block) do
        nil ->
          [[block] | rows]

        index ->
          {row, rows} = List.pop_at(rows, index)
          [[block | row] | rows]
      end
    end)
    |> Enum.map(&Enum.reverse/1)
  end

  defp find_row_index(rows, block) do
    Enum.find_index(rows, fn row ->
      row_matches?(row, block)
    end)
  end

  defp row_y(row) do
    row
    |> Enum.map(& &1.y_min)
    |> Enum.min()
  end

  defp row_matches?(row, block) do
    row_min = Enum.min(Enum.map(row, & &1.y_min))
    row_max = Enum.max(Enum.map(row, & &1.y_max))
    overlap = min(row_max, block.y_max) - max(row_min, block.y_min)

    overlap >= -6.0 or abs(block.y_min - row_min) <= 18.0
  end

  defp parse_attr(attrs, name) do
    case Regex.run(~r/#{name}="([^"]+)"/, attrs, capture: :all_but_first) do
      [value] -> String.to_float(value)
      _ -> 0.0
    end
  end

  defp extract_block_lines(block_html) do
    Regex.scan(~r/<line\b([^>]*)>(.*?)<\/line>/us, block_html, capture: :all_but_first)
    |> Enum.map(fn [line_attrs, line_html] ->
      x_min = parse_attr(line_attrs, "xMin")
      words = extract_line_words(line_html)
      text = Enum.map_join(words, " ", & &1.text)

      %{x_min: x_min, text: String.trim(text), words: words}
    end)
    |> Enum.reject(&(&1.text == ""))
  end

  defp split_block_by_indent(%{lines: []}), do: []

  defp split_block_by_indent(block) do
    groups =
      block.lines
      |> Enum.reduce([], fn line, acc ->
        case acc do
          [] ->
            [[line]]

          [current | rest] ->
            current_x = current |> hd() |> Map.fetch!(:x_min)

            if abs(line.x_min - current_x) >= 24.0 do
              [[line], current | rest]
            else
              [[line | current] | rest]
            end
        end
      end)
      |> Enum.reverse()
      |> Enum.map(&Enum.reverse/1)

    if length(groups) == 1 do
      [block_with_text(block, block.lines)]
    else
      Enum.map(groups, &block_with_text(block, &1))
    end
  end

  defp block_with_text(block, lines) do
    first = hd(lines)

    %{
      x_min: Enum.min(Enum.map(lines, & &1.x_min)),
      y_min: first.x_min * 0 + block.y_min,
      x_max: block.x_max,
      y_max: block.y_max,
      text: Enum.map_join(lines, "\n", & &1.text),
      lines: lines
    }
  end

  defp extract_line_words(line_html) do
    Regex.scan(~r/<word\b([^>]*)>(.*?)<\/word>/us, line_html, capture: :all_but_first)
    |> Enum.map(fn [attrs, word] ->
      %{
        x_min: parse_attr(attrs, "xMin"),
        x_max: parse_attr(attrs, "xMax"),
        text: html_unescape(String.trim(word))
      }
    end)
    |> Enum.reject(&(&1.text == ""))
  end

  defp html_unescape(text) do
    text
    |> String.replace("&amp;", "&")
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
    |> String.replace("&#39;", "'")
  end
end
