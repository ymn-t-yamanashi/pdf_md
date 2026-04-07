defmodule PdfMd.Page do
  @moduledoc false

  defstruct [:number, :layout, blocks: [], figure_texts: []]
end
