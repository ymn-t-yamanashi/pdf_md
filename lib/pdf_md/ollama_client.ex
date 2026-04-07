defmodule PdfMd.OllamaClient do
  @moduledoc false

  alias PdfMd.Json

  @model "gemma4:26b"
  @timeout 30_000
  @endpoint ~c"http://localhost:11434/api/generate"

  def format_page(_page, "", _document, _opts), do: {:ok, ""}

  def format_page(page, content, _document, _opts) do
    with {:ok, _apps} <- Application.ensure_all_started(:inets),
         {:ok, _apps} <- Application.ensure_all_started(:ssl) do
      payload = build_payload(page.number, content)
      headers = [{~c"content-type", ~c"application/json"}]
      request = {@endpoint, headers, ~c"application/json", payload}

      try do
        case :httpc.request(:post, request, [timeout: @timeout], body_format: :binary) do
          {:ok, {{_version, 200, _reason_phrase}, _headers, body}} ->
            case extract_response(body) do
              {:ok, response} ->
                {:ok, sanitize_response(response, content)}

              {:error, reason} ->
                {:error, reason}
            end

          {:ok, {{_version, status, _reason_phrase}, _headers, body}} ->
            {:error, {:http_error, status, body}}

          {:error, reason} ->
            {:error, reason}
        end
      catch
        :exit, reason ->
          {:error, {:http_exit, reason}}
      end
    end
  rescue
    _error ->
      {:error, :ollama_unavailable}
  end

  defp build_payload(page_number, content) do
    escaped_prompt = prompt(page_number, content) |> Json.encode_string()
    "{\"model\":\"#{@model}\",\"prompt\":\"#{escaped_prompt}\",\"stream\":false}"
  end

  defp prompt(page_number, content) do
    """
    Convert the following PDF page content into markdown without summarizing.

    Constraints:
    - Keep every `Page <n>` marker and every `[p<n>-b<m>]` evidence marker intact.
    - Do not add facts.
    - Do not move content across pages.
    - Keep Japanese text unchanged except for markdown formatting.
    - Keep figure text under a `### Figure Text` heading if present.
    - Prefer readable markdown for lists and headings.

    Target page: Page #{page_number}

    Content:
    #{content}
    """
  end

  defp sanitize_response(response, fallback_content) do
    trimmed = String.trim(response)

    cond do
      trimmed == "" -> fallback_content
      not String.contains?(trimmed, "[p") -> fallback_content
      true -> trimmed
    end
  end

  defp extract_response(body) do
    case Regex.run(~r/"response"\s*:\s*"((?:\\.|[^"])*)"/us, body, capture: :all_but_first) do
      [response] -> {:ok, Json.decode_string(response)}
      _ -> {:error, :response_not_found}
    end
  end
end
