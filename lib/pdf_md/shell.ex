defmodule PdfMd.Shell do
  @moduledoc false

  def run(command, args, opts \\ []) do
    {output, exit_status} =
      System.cmd(command, args, Keyword.merge([stderr_to_stdout: true], opts))

    case exit_status do
      0 -> {:ok, output}
      _ -> {:error, {command, exit_status, String.trim(output)}}
    end
  rescue
    error in ErlangError ->
      {:error, {command, :exec, Exception.message(error)}}
  end
end
