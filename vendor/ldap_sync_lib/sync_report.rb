# encoding: utf-8
module LdapSync
  # Collects what a synchronization did, so that it is logged as one short block:
  # a line with the totals, then a line for each user or group that was changed and
  # for each kind of problem. Without changes or problems the block is a single line.
  class SyncReport

    # Names listed for each kind of problem, the same one can affect many users
    MAX_NAMES = 5

    def initialize(source_name, dry_run: false)
      @source_name = clean(source_name)
      @dry_run     = dry_run
      @started_at  = now
      @checked     = Hash.new(0)
      @skipped     = []
      @changes     = Hash.new {|h, k| h[k] = [] }
      @problems    = Hash.new {|h, k| h[k] = [] }
    end

    # kind is :user or :group
    def checked(kind, count = 1)
      @checked[kind] += count
    end

    def skipped(reason)
      @skipped |= [clean(reason)]
    end

    def change(kind, name, description)
      @changes[[kind, clean(name)]] |= [clean(description)]
    end

    def problem(description, name, reason = nil)
      @problems[[clean(description), clean(reason)]] |= [clean(name)]
    end

    def failed(exception)
      @error = clean(exception.message)
    end

    def to_s
      prefix = @dry_run ? '[LDAP sync dry run]' : '[LDAP sync]'
      [header, *change_lines, *problem_lines].map {|line| "#{prefix} #{line}" }.join("\n")
    end

    private
      def header
        parts = []
        parts << "skipped, #{@skipped.join(', ')}" if @skipped.any?
        parts << "checked #{totals(@checked)} in #{(now - @started_at).round(1)}s" if @checked.any?
        if @changes.any?
          parts << "changed #{totals(@changes.keys.map(&:first).tally)}"
        elsif @skipped.empty?
          parts << 'no changes'
        end
        parts << pluralize(@problems.values.sum(&:size), 'problem') if @problems.any?
        parts << "stopped by an error: #{@error}" if @error
        parts << 'nothing was saved' if @dry_run

        "#{@source_name}: #{parts.join('; ')}"
      end

      def change_lines
        @changes.map {|(kind, name), descriptions| "  #{kind} #{name}: #{descriptions.join('; ')}" }
      end

      def problem_lines
        @problems.map do |(description, reason), names|
          line = "  #{description} #{names.first(MAX_NAMES).join(', ')}"
          line << " and #{names.size - MAX_NAMES} more" if names.size > MAX_NAMES
          line << ": #{reason}" unless reason.empty?
          line
        end
      end

      def totals(counts)
        counts.map {|kind, count| pluralize(count, kind) }.join(', ')
      end

      def pluralize(count, word)
        "#{count} #{word}#{'s' if count != 1}"
      end

      # Values read from ldap may be binary or contain line breaks
      def clean(text)
        text.to_s.dup.force_encoding(Encoding::UTF_8).scrub('?').gsub(/[[:cntrl:]]+/, ' ').strip
      end

      def now
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end
  end
end
