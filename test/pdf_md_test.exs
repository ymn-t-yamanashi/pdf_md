defmodule PdfMdTest do
  use ExUnit.Case

  test "convert_paths returns error for missing file" do
    assert {:error, {_, :enoent}} = PdfMd.convert_paths(["/tmp/missing.pdf"])
  end
end
