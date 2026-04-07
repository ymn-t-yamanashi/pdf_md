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

  test "english line fragments keep spaces when flattened" do
    document = %Document{
      input_path: "/tmp/sample.pdf",
      output_path: "/tmp/sample.md",
      processed_at: ~U[2025-04-07 14:00:00Z],
      pages: [
        %PdfMd.Page{
          number: 1,
          layout: "single-column",
          blocks: [
            %PdfMd.Block{
              type: :paragraph,
              evidence_id: "p1-b01",
              text: "First sample\nblock data"
            }
          ],
          figure_texts: []
        }
      ]
    }

    markdown = Document.to_markdown(document)
    assert markdown =~ "First sample block data"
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

    document = %Document{
      input_path: "/tmp/sample.pdf",
      output_path: "/tmp/sample.md",
      processed_at: ~U[2025-04-07 14:00:00Z],
      pages: [built]
    }

    markdown = Document.to_markdown(document)

    assert markdown =~ "１箇所目のサンプルデータです"
    assert markdown =~ "２箇所目のサンプルデータです"
  end

  test "multi-column groups remain separate sentences" do
    page_text = """
    １箇所目のサンプル   ２箇所目のサンプル
      データです       データです


    ３箇所目のサンプル       ４箇所目の
      データです        サンプル
                  データです
    """

    {:ok, built} = Document.build_page_for_test(page_text, 1, [])

    document = %Document{
      input_path: "/tmp/sample.pdf",
      output_path: "/tmp/sample.md",
      processed_at: ~U[2025-04-07 14:00:00Z],
      pages: [built]
    }

    markdown = Document.to_markdown(document)

    assert markdown =~ "１箇所目のサンプルデータです"
    assert markdown =~ "２箇所目のサンプルデータです"
    assert markdown =~ "３箇所目のサンプルデータです"
    assert markdown =~ "４箇所目のサンプルデータです"
  end

  test "three-column groups stay as three separate blocks" do
    page_text = """
    First block   Second block   Third block
    data line     data line      data line
    """

    {:ok, built} = Document.build_page_for_test(page_text, 1, [])

    document = %Document{
      input_path: "/tmp/sample.pdf",
      output_path: "/tmp/sample.md",
      processed_at: ~U[2025-04-07 14:00:00Z],
      pages: [built]
    }

    markdown = Document.to_markdown(document)

    assert markdown =~ "First block data line"
    assert markdown =~ "Second block data line"
    assert markdown =~ "Third block data line"
  end

  test "table blocks are rendered as markdown tables" do
    layout = %{
      blocks: [
        %{
          x_min: 72.0,
          y_min: 72.0,
          text: "Name Count\nAlpha 10\nBeta 20",
          lines: [
            %{
              x_min: 72.0,
              text: "Name Count",
              words: [
                %{x_min: 72.0, x_max: 100.0, text: "Name"},
                %{x_min: 150.0, x_max: 190.0, text: "Count"}
              ]
            },
            %{
              x_min: 72.0,
              text: "Alpha 10",
              words: [
                %{x_min: 72.0, x_max: 108.0, text: "Alpha"},
                %{x_min: 150.0, x_max: 164.0, text: "10"}
              ]
            },
            %{
              x_min: 72.0,
              text: "Beta 20",
              words: [
                %{x_min: 72.0, x_max: 102.0, text: "Beta"},
                %{x_min: 150.0, x_max: 164.0, text: "20"}
              ]
            }
          ]
        }
      ]
    }

    page = Document.build_page_for_test_with_layout("", layout, 1, [])

    markdown =
      %Document{
        input_path: "/tmp/sample.pdf",
        output_path: "/tmp/sample.md",
        processed_at: ~U[2025-04-07 14:00:00Z],
        pages: [page]
      }
      |> Document.to_markdown()

    assert markdown =~ "| Name | Count |"
    assert markdown =~ "| Alpha | 10 |"
    assert markdown =~ "| Beta | 20 |"
  end
end
