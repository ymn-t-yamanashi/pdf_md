defmodule PdfMd.DocumentTest do
  use ExUnit.Case, async: true

  alias PdfMd.Document

  test "output_path changes extension to md" do
    assert Document.output_path("/tmp/sample.pdf") == "/tmp/sample.md"
  end

  test "markdown includes page markers and front matter" do
    document = %Document{
      input_path: "/tmp/sample.pdf",
      output_path: "/tmp/sample.md",
      processed_at: ~U[2025-04-07 14:00:00Z],
      pages: [
        %PdfMd.Page{
          number: 1,
          layout: "single-column",
          blocks: [
            %PdfMd.Block{type: :paragraph, evidence_id: "p1-b01", text: "本文です"}
          ],
          figure_texts: [
            %PdfMd.Block{type: :figure_text, evidence_id: "p1-b02", text: "Figure note"}
          ]
        }
      ]
    }

    markdown = Document.to_markdown(document)

    assert markdown =~ "source_file: sample.pdf"
    assert markdown =~ "## Page 1"
    assert markdown =~ "<!-- layout: single-column -->"
    assert markdown =~ "本文です"
    assert markdown =~ "### Figure Text"
    refute markdown =~ "[p1-b01]"
  end

  test "multi-column text is reordered left before right" do
    page_text = """
    left a      right a
    left b      right b
    """

    {:ok, built} =
      Document.build_page_for_test(page_text, 1, [])

    assert Enum.at(built.blocks, 0).text =~ "left a"
    assert Enum.at(built.blocks, 0).text =~ "left b"
    assert Enum.at(built.blocks, 1).text =~ "right a"
  end

  test "multi-column reorder ignores missing right column values" do
    page_text = """
    left a      right a
    left only
    """

    {:ok, built} = Document.build_page_for_test(page_text, 1, [])

    assert Enum.at(built.blocks, 0).text =~ "left a"
    assert Enum.at(built.blocks, 0).text =~ "left only"
    assert List.last(built.blocks).text =~ "right a"
  end

  test "short column gaps in cjk text are treated as multi-column" do
    page_text = """
    １箇所目のサンプル   ２箇所目のサンプル
      データです       データです
    """

    {:ok, built} = Document.build_page_for_test(page_text, 1, [])

    assert built.layout == "multi-column"
    assert Enum.at(built.blocks, 0).text == "１箇所目のサンプル\nデータです"
    assert Enum.at(built.blocks, 1).text == "２箇所目のサンプル\nデータです"
  end
end
