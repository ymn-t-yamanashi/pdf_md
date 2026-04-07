defmodule Mix.Tasks.PdfMd do
  use Mix.Task

  @shortdoc "Convert PDF files to markdown"

  @impl Mix.Task
  def run(args) do
    case PdfMd.CLI.run(args) do
      :ok ->
        :ok

      {:error, message} ->
        Mix.raise(message)
    end
  end
end
