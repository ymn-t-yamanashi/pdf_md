defmodule PdfMd do
  @moduledoc false

  alias PdfMd.Document

  def convert_paths(paths, opts \\ []) when is_list(paths) do
    Enum.reduce_while(paths, {:ok, []}, fn path, {:ok, acc} ->
      case convert_path(path, opts) do
        {:ok, output_path} -> {:cont, {:ok, [output_path | acc]}}
        {:error, reason} -> {:halt, {:error, {path, reason}}}
      end
    end)
    |> case do
      {:ok, outputs} -> {:ok, Enum.reverse(outputs)}
      error -> error
    end
  end

  def convert_path(path, opts \\ []) do
    with {:ok, document} <- Document.build(path, opts),
         markdown <- Document.to_markdown(document),
         :ok <- File.write(Document.output_path(document), markdown) do
      {:ok, Document.output_path(document)}
    end
  end
end
