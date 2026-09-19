class Munge < Formula
  desc "Uid 'N' Gid Emporium - authentication service for HPC clusters"
  homepage "https://dun.github.io/munge/"
  url "https://github.com/dun/munge/releases/download/munge-0.5.18/munge-0.5.18.tar.xz"
  sha256 "39c3ec6ef5604bfa206e8aa10fc05d5119040f6de4a554bc0fb98ca1aed838dc"
  license any_of: ["GPL-3.0-or-later", "LGPL-3.0-or-later"]

  depends_on "openssl@3"

  def install
    system "./configure", *std_configure_args,
                           "--sysconfdir=/etc",
                           "--localstatedir=/var",
                           "--runstatedir=/var/run"
    system "make"
    system "make", "install"
    pkgshare.mkpath
    ["setup-munge-service.sh", "uninstall-munge-service.sh"].each do |script|
      cp "#{__dir__}/../#{script}", pkgshare/script
      chmod 0755, pkgshare/script
    end
  end

  def caveats
    <<~EOS
        Use the following script to install as a system service
        sudo #{pkgshare}/setup-munge-service.sh

        To remove it, run this BEFORE `brew uninstall mungeä
        sudo #{pkgshare}/uninstall-munge-service.sh [--purge]
    EOS
  end

  test do
    system bin/"munge", "--version"
    system sbin/"munged", "--version"
  end
end
