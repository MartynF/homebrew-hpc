class Slurm < Formula
  desc "Workload manager (macOS port)"
  homepage "https://github.com/MartynF/slurm-macport"
  license "GPL-2.0-or-later"

  # No stable release: build the macOS port branch with `brew install --HEAD`.
  head "https://github.com/MartynF/slurm-macport.git", branch: "macos-merged"

  depends_on "autoconf" => :build
  depends_on "automake" => :build
  depends_on "libtool" => :build
  depends_on "pkgconf" => :build
  depends_on "hwloc"
  depends_on "json-c"
  depends_on "libevent"
  depends_on "libyaml"
  depends_on "lz4"
  depends_on "martynf/hpc/munge"
  depends_on "openssl@3"
  depends_on "pmix"
  depends_on "readline"

  def install
    # The tracked configure and Makefile.in files may come from other
    # autotools versions, so regenerate them.
    system "autoreconf", "-fi"
    system "./configure", *std_configure_args,
           "--sysconfdir=#{etc}/slurm",
           "--with-munge=#{formula_opt_prefix("martynf/hpc/munge")}",
           "--with-hwloc=#{formula_opt_prefix("hwloc")}",
           "--with-json=#{formula_opt_prefix("json-c")}",
           "--with-yaml=#{formula_opt_prefix("libyaml")}",
           "--with-lz4=#{formula_opt_prefix("lz4")}",
           "--with-pmix=#{formula_opt_prefix("pmix")}"
    system "make", "-j#{ENV.make_jobs}"
    system "make", "install"
  end

  test do
    system bin/"squeue", "--version"
    system sbin/"slurmd", "--version"
  end
end
