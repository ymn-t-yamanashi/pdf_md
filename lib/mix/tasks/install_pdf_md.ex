defmodule Mix.Tasks.InstallPdfMd do
  use Mix.Task

  @shortdoc "Install the pdf_md executable into a bin directory"

  @default_bin_dir Path.expand("~/.local/bin")

  @impl Mix.Task
  def run(args) do
    target_dir =
      case args do
        [] -> @default_bin_dir
        [dir] -> Path.expand(dir)
        _ -> Mix.raise("Usage: mix install_pdf_md [target_dir]")
      end

    Mix.Task.run("build_pdf_md")
    File.mkdir_p!(target_dir)

    source = Path.join(File.cwd!(), "pdf_md")
    target = Path.join(target_dir, "pdf_md")

    File.cp!(source, target)
    File.chmod!(target, 0o755)

    Mix.shell().info("installed #{target}")
  end
end
