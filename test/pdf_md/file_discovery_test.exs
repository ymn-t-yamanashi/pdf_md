defmodule PdfMd.FileDiscoveryTest do
  use ExUnit.Case, async: true

  alias PdfMd.FileDiscovery

  test "filters non-pdf paths when args are provided" do
    paths = FileDiscovery.discover(["/tmp/a.pdf", "/tmp/b.txt"])
    assert paths == ["/tmp/a.pdf"]
  end
end
