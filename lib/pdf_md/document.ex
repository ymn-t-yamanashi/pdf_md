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
         {:ok, figure_texts} <- Ocr.extract_figure_texts(input_path, opts) do
      pages =
        page_texts
        |> Enum.with_index(1)
        |> Enum.map(fn {page_text, page_number} ->
          build_page(page_text, page_number, Map.get(figure_texts, page_number, []))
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
      {:ok, build_page(page_text, page_number, figure_texts)}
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
    "### " <> text
  end

  defp block_to_markdown(%Block{type: :list_item, text: text, evidence_id: evidence_id}) do
    _ = evidence_id
    "- " <> text
  end

  defp block_to_markdown(%Block{type: :table, text: text, evidence_id: evidence_id}) do
    _ = evidence_id
    text
  end

  defp block_to_markdown(%Block{text: text, evidence_id: evidence_id}) do
    _ = evidence_id
    text
  end

  defp build_page(page_text, page_number, figure_texts) do
    layout = infer_layout(page_text)

    blocks =
      page_text
      |> reorder_text(layout)
      |> String.split(~r/\n\s*\n/u, trim: true)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))
      |> expand_blocks()
      |> Enum.with_index(1)
      |> Enum.map(fn {block_text, index} ->
        %Block{
          type: infer_block_type(block_text),
          text: normalize_text(block_text),
          evidence_id: evidence_id(page_number, index)
        }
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
      layout: layout,
      blocks: blocks,
      figure_texts: figure_blocks
    }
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
    end)
  end

  defp list_line?(line), do: String.starts_with?(line, ["- ", "* ", "• "])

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
    {left, right} =
      page_text
      |> String.split("\n")
      |> Enum.reduce({[], []}, fn line, {left_acc, right_acc} ->
        case split_columns(line) do
          {nil, nil} ->
            {[line | left_acc], right_acc}

          {left_col, nil} ->
            {prepend_if_present(left_acc, left_col), right_acc}

          {left_col, right_col} ->
            {prepend_if_present(left_acc, left_col), prepend_if_present(right_acc, right_col)}
        end
      end)

    [Enum.reverse(left), Enum.reverse(right)]
    |> Enum.map(fn lines ->
      lines
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&String.trim_trailing/1)
      |> Enum.drop_while(&(&1 == ""))
    end)
    |> Enum.reject(&(&1 == []))
    |> Enum.map(&Enum.join(&1, "\n"))
    |> Enum.join("\n\n")
  end

  defp split_columns(line) do
    case Regex.split(~r/\s{3,}/u, line, parts: 2) do
      [single] ->
        trimmed = String.trim_trailing(single)
        if trimmed == "", do: {nil, nil}, else: {trimmed, nil}

      [left, right] ->
        left = String.trim_trailing(left)
        right = String.trim(right)
        {blank_to_nil(left), blank_to_nil(right)}
    end
  end

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value), do: value

  defp prepend_if_present(list, nil), do: list
  defp prepend_if_present(list, value), do: [value | list]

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
