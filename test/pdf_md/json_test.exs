defmodule PdfMd.JsonTest do
  use ExUnit.Case, async: true

  alias PdfMd.Json

  test "encodes and decodes json strings" do
    source = "a\"b\nc\\d"
    assert source |> Json.encode_string() |> Json.decode_string() == source
  end
end
