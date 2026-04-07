defmodule PdfMd.CLITest do
  use ExUnit.Case, async: true

  test "returns error when no pdf files are found" do
    cwd = File.cwd!()

    tmp_dir =
      Path.join(
        System.tmp_dir!(),
        "pdf_md_cli_test_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.mkdir_p!(tmp_dir)

    try do
      File.cd!(tmp_dir, fn ->
        assert {:error, "No PDF files found"} = PdfMd.CLI.run([])
      end)
    after
      File.cd!(cwd)
      File.rm_rf!(tmp_dir)
    end
  end
end
