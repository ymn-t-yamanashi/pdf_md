defmodule PdfMd.Ocr do
  @moduledoc false

  alias PdfMd.Pdf
  alias PdfMd.Shell

  def extract_figure_texts(input_path, _opts \\ []) do
    with :ok <- Pdf.ensure_tool("pdfimages"),
         :ok <- Pdf.ensure_tool("tesseract") do
      tmp_dir =
        Path.join(
          System.tmp_dir!(),
          "pdf_md_" <> Integer.to_string(System.unique_integer([:positive]))
        )

      File.mkdir_p!(tmp_dir)

      result =
        with {:ok, listing} <- Shell.run("pdfimages", ["-list", input_path]),
             :ok <- extract_images(input_path, tmp_dir),
             image_pages <- parse_image_pages(listing),
             {:ok, texts} <- ocr_images(image_pages, tmp_dir) do
          {:ok, texts}
        end

      File.rm_rf(tmp_dir)
      result
    else
      {:error, {:missing_tool, "tesseract"}} ->
        {:ok, %{}}

      {:error, {:missing_tool, "pdfimages"}} ->
        with :ok <- Pdf.ensure_tool("pdftoppm"),
             :ok <- Pdf.ensure_tool("tesseract") do
          extract_with_pdftoppm(input_path)
        else
          {:error, {:missing_tool, "tesseract"}} -> {:ok, %{}}
        end

      error ->
        error
    end
  end

  defp extract_images(input_path, tmp_dir) do
    prefix = Path.join(tmp_dir, "image")

    case Shell.run("pdfimages", ["-png", input_path, prefix]) do
      {:ok, _output} -> :ok
      {:error, _reason} = error -> error
    end
  end

  defp ocr_images(image_pages, tmp_dir) do
    texts =
      image_pages
      |> Enum.reduce(%{}, fn {index, page_number}, acc ->
        path =
          Path.join(
            tmp_dir,
            "image-" <> String.pad_leading(Integer.to_string(index - 1), 3, "0") <> ".png"
          )

        case File.exists?(path) do
          true ->
            case Shell.run("tesseract", [path, "stdout", "-l", "jpn+eng", "--psm", "6"]) do
              {:ok, text} ->
                text = String.trim(text)

                if text == "" do
                  acc
                else
                  Map.update(acc, page_number, [text], &[text | &1])
                end

              {:error, _reason} ->
                acc
            end

          false ->
            acc
        end
      end)
      |> Enum.map(fn {page, page_texts} -> {page, Enum.reverse(page_texts)} end)
      |> Map.new()

    {:ok, texts}
  end

  defp parse_image_pages(listing) do
    listing
    |> String.split("\n", trim: true)
    |> Enum.drop(2)
    |> Enum.map(&String.split(&1, ~r/\s+/, trim: true))
    |> Enum.reject(&(length(&1) < 2))
    |> Enum.with_index(1)
    |> Enum.map(fn {columns, index} ->
      {index, String.to_integer(hd(columns))}
    end)
  end

  defp extract_with_pdftoppm(input_path) do
    tmp_dir =
      Path.join(
        System.tmp_dir!(),
        "pdf_md_ppm_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.mkdir_p!(tmp_dir)
    prefix = Path.join(tmp_dir, "page")

    result =
      with {:ok, _output} <- Shell.run("pdftoppm", ["-png", input_path, prefix]),
           page_images <- page_image_paths(tmp_dir),
           {:ok, texts} <- ocr_page_images(page_images) do
        {:ok, texts}
      end

    File.rm_rf(tmp_dir)
    result
  end

  defp page_image_paths(tmp_dir) do
    tmp_dir
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".png"))
    |> Enum.sort()
    |> Enum.with_index(1)
    |> Enum.map(fn {file, page_number} -> {page_number, Path.join(tmp_dir, file)} end)
  end

  defp ocr_page_images(page_images) do
    texts =
      page_images
      |> Enum.reduce(%{}, fn {page_number, path}, acc ->
        case Shell.run("tesseract", [path, "stdout", "-l", "jpn+eng", "--psm", "11"]) do
          {:ok, text} ->
            cleaned =
              text
              |> String.trim()
              |> limit_noise()

            if cleaned == "" do
              acc
            else
              Map.put(acc, page_number, [cleaned])
            end

          {:error, _reason} ->
            acc
        end
      end)

    {:ok, texts}
  end

  defp limit_noise(text) do
    text
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(String.length(&1) < 2))
    |> Enum.join("\n")
  end
end
