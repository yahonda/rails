# frozen_string_literal: true

puts "  #{RUBY_DESCRIPTION}"
["/bin/sh", "sh"].each do |shell|
  result = system(shell, "-c", "command -v ruby", out: File::NULL, err: File::NULL)
  puts format("  system(%p, \"-c\", \"command -v ruby\") => %p", shell, result)
end
