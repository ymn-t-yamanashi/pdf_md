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

  def ensure_tool(tool) do
    case System.find_executable(tool) do
      nil -> {:error, {:missing_tool, tool}}
      _path -> :ok
    end
  end
end
