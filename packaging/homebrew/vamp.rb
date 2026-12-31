# The template of the Homebrew formula. The release workflow fills in the version and the two checksums and
# attaches the result to the release; that file goes into a tap as Formula/vamp.rb.
class Vamp < Formula
  desc "Run and fork compiled mobile apps on an infinite canvas"
  homepage "https://github.com/bkase/vamp"
  version "@VERSION@"
  license "Apache-2.0"

  depends_on arch: :arm64

  on_macos do
    url "https://github.com/bkase/vamp/releases/download/v@VERSION@/vamp-@VERSION@-macos-arm64.tar.gz"
    sha256 "@SHA256_MACOS_ARM64@"
  end

  on_linux do
    url "https://github.com/bkase/vamp/releases/download/v@VERSION@/vamp-@VERSION@-linux-arm64.tar.gz"
    sha256 "@SHA256_LINUX_ARM64@"
  end

  def install
    # vamp follows the link to itself and finds the canvas and the fonts next to its real file.
    libexec.install "vamp", "web", "fonts"
    bin.install_symlink libexec/"vamp"
  end

  def caveats
    <<~EOS
      An app runs with your rights: vamp is no sandbox. Only run apps you trust.
    EOS
  end

  test do
    assert_match "usage: vamp", shell_output("#{bin}/vamp 2>&1", 2)
    assert_path_exists libexec/"web/viewer.wasm"
    assert_path_exists libexec/"fonts/Inter.ttf"
  end
end
