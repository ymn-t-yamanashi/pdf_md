defmodule Mix.Tasks.BuildPdfMd do
  use Mix.Task

  @shortdoc "Build the pdf_md executable"

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("escript.build")
  end
end
