defmodule PdfMd.FileDiscovery do
  @moduledoc false

  def discover([]) do
    "."
    |> File.ls!()
    |> Enum.filter(&(Path.extname(&1) |> String.downcase() == ".pdf"))
    |> Enum.sort()
    |> Enum.map(&Path.expand/1)
  end

  def discover(paths) do
    paths
    |> Enum.map(&Path.expand/1)
    |> Enum.filter(&(Path.extname(&1) |> String.downcase() == ".pdf"))
  end
end
