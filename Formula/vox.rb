class Vox < Formula
  desc "Transcribe speech locally on Apple Silicon with on-demand language packs"
  homepage "https://github.com/wtfsayo/homebrew-tap#vox"
  url "https://github.com/wtfsayo/homebrew-tap/releases/download/vox-v0.2.0/vox-0.2.0-macos-arm64.tar.gz"
  version "0.2.0"
  sha256 "1209d5b825bfc2f2b4a82040bc10ee787d44acd5bae49b3639a9aac5f1d96fae"
  license all_of: ["MIT", "Apache-2.0"]
  revision 1

  depends_on arch: :arm64
  depends_on "ffmpeg"
  depends_on macos: :sequoia
  depends_on "python@3.12"

  allow_network_access! :build
  # Python wheels have no room for absolute Cellar paths in their Mach-O headers.
  preserve_rpath

  def install
    system Formula["python@3.12"].opt_bin/"python3.12", "-m", "venv", libexec
    python = libexec/"bin/python"
    system python, "-m", "pip", "--isolated", "--disable-pip-version-check", "install",
           "--only-binary=:all:", "--require-hashes", "-r", "requirements.txt"
    system python, "-m", "pip", "--isolated", "install", "--no-index", "--no-deps",
           "vox_local_asr-#{version}-py3-none-macosx_15_0_arm64.whl"
    system python, "-m", "pip", "check"
    native = libexec/"lib/python3.12/site-packages/vox/lib/libtinyasr.dylib"
    system "/usr/bin/install_name_tool", "-id", "@rpath/libtinyasr.dylib", native
    system "/usr/bin/codesign", "--force", "--sign", "-", native
    bin.install_symlink libexec/"bin/vox"
    pkgshare.install "benchmarks", "requirements.txt"
    doc.install "README.md", "LICENSE", "NOTICE"
  end

  test do
    ENV["VOX_HOME"] = testpath/"empty-cache"
    assert_equal version.to_s, shell_output("#{bin}/vox --version").strip
    plan = JSON.parse(shell_output("#{bin}/vox fetch -l hinglish --dry-run --json"))
    assert_equal "tinyasr", plan.fetch("engine")
    assert_equal "hi-mr-ur", plan.dig("model", "pack")
    refute_path_exists testpath/"empty-cache"
    system libexec/"bin/python", "-c", "from vox.doctor import _native; assert _native()"
  end
end
