# frozen_string_literal: true

# Reports how the `find_cmd` of rails/rails#58954 behaves on this machine.
# It only reports; it never fails the job.

require "rbconfig"
require "tmpdir"
require "fileutils"

def section(title)
  puts
  puts "== #{title}"
end

def probe(shell, command)
  system(shell, "-c", "command -v #{command}", out: File::NULL, err: File::NULL)
end

# The lookup byroot asked for on rails/rails#58518: a bare `sh`.
def find_cmd_with_bare_sh(*commands)
  commands.find { |command| probe("sh", command) } || commands.last
end

module ActiveRecord
  module Tasks
  end
end
source = File.expand_path("rails/activerecord/lib/active_record/tasks/abstract_tasks.rb", __dir__)
load source
TASKS = ActiveRecord::Tasks::AbstractTasks.allocate

def find_cmd_from_pull_request(*commands)
  TASKS.send(:find_cmd, *commands)
end

def report(label)
  section label
  %w[mariadb-dump mysqldump mariadb mysql no-such-command].each do |command|
    puts format("  %-16s /bin/sh: %-6s sh: %s", command, probe("/bin/sh", command).inspect, probe("sh", command).inspect)
  end
  puts "  find_cmd of the pull request (/bin/sh):"
  puts "    dump => #{find_cmd_from_pull_request("mariadb-dump", "mysqldump").inspect}"
  puts "    load => #{find_cmd_from_pull_request("mariadb", "mysql").inspect}"
  puts "  the same lookup with a bare `sh`:"
  puts "    dump => #{find_cmd_with_bare_sh("mariadb-dump", "mysqldump").inspect}"
  puts "    load => #{find_cmd_with_bare_sh("mariadb", "mysql").inspect}"
end

section "Environment"
puts "  #{RUBY_DESCRIPTION}"
puts "  host_os: #{RbConfig::CONFIG["host_os"]}, EXEEXT: #{RbConfig::CONFIG["EXEEXT"].inspect}"
puts "  pwd: #{Dir.pwd}"
puts "  abstract_tasks.rb at: #{`git -C rails rev-parse HEAD`.strip}"
puts "  find_cmd source:"
puts File.readlines(source).each_cons(5).find { |lines| lines.first.include?("def find_cmd") }.map { |line| "    #{line}" }
bin_sh = File.expand_path("/bin/sh")
puts "  File.expand_path(\"/bin/sh\"): #{bin_sh}"
["", ".exe"].each { |ext| puts "  File.exist?(#{(bin_sh + ext).inspect}): #{File.exist?(bin_sh + ext)}" }

windows = RbConfig::CONFIG["host_os"].match?(/mswin|mingw|cygwin/)
locate = windows ? "where.exe" : "which"
section "What is on the PATH before anything is changed"
%w[sh bash ridk mariadb-dump mysqldump mariadb mysql].each do |command|
  found = `#{locate} #{command} 2>#{File::NULL}`.lines.map(&:strip)
  puts format("  %-13s %s", command, found.empty? ? "(not found)" : found.join(" | "))
end

section "PATH entries that mention msys, git or ruby"
ENV["PATH"].to_s.split(File::PATH_SEPARATOR).grep(/msys|git|ruby/i).each { |dir| puts "  #{dir}" }

report "1. PATH as the runner provides it"

original_path = ENV["PATH"]
Dir.mktmpdir do |dir|
  ext = RbConfig::CONFIG["EXEEXT"]
  harmless = windows ? File.join(ENV.fetch("SystemRoot"), "System32", "whoami.exe") : "/usr/bin/true"
  %w[mariadb-dump mariadb].each { |command| FileUtils.cp(harmless, File.join(dir, "#{command}#{ext}")) }
  stubs = windows ? dir.tr("/", "\\") : dir

  ENV["PATH"] = [stubs, original_path].join(File::PATH_SEPARATOR)
  report "2. Stub mariadb-dump and mariadb first on the PATH, `sh` still on the PATH if it was"

  system_dirs = windows ? [File.join(ENV.fetch("SystemRoot"), "System32").tr("/", "\\")] : ["/nonexistent"]
  ENV["PATH"] = [stubs, *system_dirs].join(File::PATH_SEPARATOR)
  report "3. Stub mariadb-dump and mariadb on the PATH, no `sh` on the PATH"
ensure
  ENV["PATH"] = original_path
end
