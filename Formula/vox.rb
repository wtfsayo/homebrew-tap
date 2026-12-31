class Vox < Formula
  desc "Record meetings and transcribe speech locally with on-demand language packs"
  homepage "https://github.com/wtfsayo/vox"
  version "0.4.0"
  license all_of: ["MIT", "Apache-2.0"]

  on_arm do
    url "https://github.com/wtfsayo/vox/releases/download/v0.4.0/vox-0.4.0-macos-arm64.tar.gz"
    sha256 "16da47b331ead259c7408ed1e87bea632e4fdfe7097e8d6359a44f12f45f90e5"

    depends_on "ffmpeg"
    depends_on "python@3.12"
  end

  on_intel do
    url "https://github.com/wtfsayo/vox/releases/download/v0.4.0/vox-0.4.0-macos-amd64.tar.gz"
    sha256 "f8d1f143af918cb9f31c877618d18cfd65cbe99a60e74d7842366db83ca4e9f5"

    # Homebrew no longer bottles Python or FFmpeg for Intel Macs.
    resource "python" do
      url "https://github.com/astral-sh/python-build-standalone/releases/download/20261215/cpython-3.12.16%2B20261215-x86_64-apple-darwin-install_only_stripped.tar.gz"
      sha256 "c6383b7e07bfda82bde259e716b1a66b57e794601bc883c4a60a14d5685fa995"
    end

    resource "ffmpeg" do
      url "https://evermeet.cx/ffmpeg/ffmpeg-9.1.zip"
      sha256 "9962f7b3c01af9ac89673c91df9ef998343a280ac0857c295e2d2a301820598a"
    end

    resource "ffprobe" do
      url "https://evermeet.cx/ffmpeg/ffprobe-9.1.zip"
      sha256 "fe81b028c213d6387a5c6b315692b3ceddcd31eb6dae55bbcae257a862573918"
    end
  end

  depends_on macos: :sequoia

  allow_network_access! :build
  # Python wheels have no room for absolute Cellar paths in their Mach-O headers.
  preserve_rpath

  def install
    if Hardware::CPU.intel?
      (libexec/"runtime").install resource("python")
      system libexec/"runtime/bin/python3.12", "-m", "venv", libexec
      %w[ffmpeg ffprobe].each { |tool| (libexec/"bin").install resource(tool) }
    else
      system Formula["python@3.12"].opt_bin/"python3.12", "-m", "venv", libexec
    end
    python = libexec/"bin/python"
    system python, "-m", "pip", "--isolated", "--disable-pip-version-check", "install",
           "--only-binary=:all:", "--require-hashes", "-r", "requirements.txt"
    system python, "-m", "pip", "--isolated", "install", "--no-index", "--no-deps",
           Dir["vox_local_asr-#{version}-py3-none-macosx_15_0_*.whl"].fetch(0)
    system python, "-m", "pip", "check"
    native = (libexec/"lib/python3.12/site-packages/vox/lib").glob("**/libtinyasr.dylib").fetch(0)
    system "/usr/bin/install_name_tool", "-id", "@rpath/libtinyasr.dylib", native
    system "/usr/bin/codesign", "--force", "--sign", "-", native
    if Hardware::CPU.intel?
      (bin/"vox").write_env_script libexec/"bin/vox", PATH: "#{libexec}/bin:$PATH"
    else
      bin.install_symlink libexec/"bin/vox"
    end
    pkgshare.install "benchmarks", "requirements.txt"
    doc.install "README.md", "LICENSE", "NOTICE"
  end

  test do
    ENV["VOX_HOME"] = testpath/"empty-cache"
    assert_equal version.to_s, shell_output("#{bin}/vox --version").strip
    %w[fast quality].each do |mode|
      rows = JSON.parse(shell_output("#{bin}/vox languages --ranked --mode #{mode} --json")).fetch("languages")
      assert_equal (1..70).to_a, rows.map { |row| row.fetch("rank") }
      assert_equal 70, rows.map { |row| row.fetch("iso3") }.uniq.size
    end
    plan = JSON.parse(shell_output("#{bin}/vox record -l es --mode fast --dry-run --json"))
    assert_equal "both", plan.fetch("source")
    assert_equal "en-es-it-pt", plan.dig("model", "pack")
    assert_predicate (libexec/"lib/python3.12/site-packages/vox/lib").glob("**/vox-capture").fetch(0), :executable?
    refute_path_exists testpath/"empty-cache"
    system libexec/"bin/python", "-c", "from vox.doctor import _native; assert _native()"
  end
end
