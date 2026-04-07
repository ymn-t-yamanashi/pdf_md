defmodule PdfMd.CLI do
  @moduledoc false

  alias PdfMd.FileDiscovery

  def main(args) do
    case run(args) do
      :ok ->
        :ok

      {:error, message} ->
        IO.puts(:stderr, message)
        System.halt(1)
    end
  end

  def run(args) do
    paths = FileDiscovery.discover(args)

    if paths == [] do
      {:error, "No PDF files found"}
    else
      case PdfMd.convert_paths(paths) do
        {:ok, outputs} ->
          Enum.each(outputs, &IO.puts("wrote #{&1}"))
          :ok

        {:error, {path, reason}} ->
          {:error, "Failed to convert #{path}: #{format_reason(reason)}"}
      end
    end
  end

  defp format_reason({:missing_tool, tool}), do: "missing required tool #{tool}"
  defp format_reason(:enoent), do: "input file not found"
  defp format_reason(:not_pdf), do: "input file is not a PDF"
  defp format_reason({command, status, output}), do: "#{command} exited with #{status}: #{output}"
  defp format_reason(reason), do: inspect(reason)
end
